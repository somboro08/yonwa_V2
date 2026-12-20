// Package app assemble les modules : c'est le seul endroit qui connaît les implémentations concrètes.
// Changer de fournisseur (IA, paiement, stockage, e-mail) se fait ici ou par configuration.
package app

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/config"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/admin"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/ai"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/artisan"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/booking"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/catalog"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/content"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/mail"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/messaging"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/payments"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/storage"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/audit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/idempotency"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/migrate"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
	"github.com/somboro08/yonwa_v2/backend/migrations"
)

// Version est injectée à la compilation (-ldflags "-X .../app.Version=...").
var Version = "dev"

type App struct {
	Cfg     *config.Config
	Log     *slog.Logger
	DB      *db.DB
	Guard   *auth.Guard
	Storage *storage.Manager
	Pay     *payments.Registry
	AIChain *ai.Chain

	limiter ratelimit.Limiter
	pgLim   *ratelimit.Postgres
	memLim  *ratelimit.Memory
	handler http.Handler
}

// New construit l'application complète. La base doit être joignable.
func New(ctx context.Context, cfg *config.Config, log *slog.Logger) (*App, error) {
	enc, err := seal.ParseKeyring(cfg.EncryptionKeys)
	if err != nil {
		return nil, fmt.Errorf("ENCRYPTION_KEYS : %w", err)
	}
	signRing, err := seal.ParseKeyring(cfg.SigningKeys)
	if err != nil {
		return nil, fmt.Errorf("TOKEN_SIGNING_KEYS : %w", err)
	}
	signer := seal.NewSigner(signRing)

	d, err := db.Open(ctx, db.Options{URL: cfg.DatabaseURL, ReplicaURL: cfg.DatabaseReplicaURL, MaxConns: cfg.DBMaxConns,
		MinConns: cfg.DBMinConns, ExecMode: cfg.DBExecMode, AppName: "yonwa-api"})
	if err != nil {
		return nil, err
	}
	if cfg.AutoMigrate {
		res, err := migrate.Up(ctx, d.Pool(), migrations.FS, log)
		if err != nil {
			d.Close()
			return nil, fmt.Errorf("migrations : %w", err)
		}
		log.Info("migrations appliquées", "nouvelles", len(res.Applied), "déjà_faites", res.Skipped)
	}

	a := &App{Cfg: cfg, Log: log, DB: d}
	ip, err := httpx.NewClientIP(cfg.TrustedProxies)
	if err != nil {
		return nil, err
	}

	// --- limitation de débit ---
	a.memLim = ratelimit.NewMemory()
	a.pgLim = ratelimit.NewPostgres(d.Pool())
	switch cfg.RateLimitBackend {
	case "memory":
		a.limiter = a.memLim
	case "postgres":
		a.limiter = a.pgLim
	default:
		a.limiter = &ratelimit.Layered{Local: a.memLim, Shared: a.pgLim, Log: log}
	}

	auditLog := audit.New(d, ip, log)

	// --- auth ---
	verifier := auth.NewVerifier(auth.VerifierOptions{HMACSecret: cfg.SupabaseJWTSecret, JWKSURL: cfg.SupabaseJWKSURL,
		Issuer: cfg.JWTIssuer, Audience: cfg.JWTAudience})
	a.Guard = auth.NewGuard(verifier, d, cfg.AuthRoleCacheTTL, log)

	// --- stockage ---
	a.Storage, err = buildStorage(cfg, log)
	if err != nil {
		return nil, err
	}

	// --- paiements ---
	a.Pay = buildPayments(cfg, log)
	paySvc := &payments.Service{DB: d, Reg: a.Pay, Keys: enc, Audit: auditLog, Log: log}

	// --- e-mail ---
	var mailer mail.Provider = mail.Noop{}
	if cfg.Mail.Provider == "resend" && cfg.Mail.APIKey != "" && cfg.Mail.From != "" {
		mailer = mail.NewResend(cfg.Mail.APIKey, cfg.Mail.From, cfg.Mail.FromName)
	} else {
		log.Warn("e-mail non configuré : les billets ne seront pas envoyés par e-mail")
	}

	// --- IA ---
	var provs []ai.Provider
	for _, n := range cfg.AI.Providers {
		switch n {
		case "mistral":
			if cfg.AI.MistralKey != "" {
				provs = append(provs, ai.NewMistral(cfg.AI.MistralKey, cfg.AI.MistralModel))
			}
		case "gemini":
			if cfg.AI.GeminiKey != "" {
				provs = append(provs, ai.NewGemini(cfg.AI.GeminiKey, cfg.AI.GeminiModel))
			}
		}
	}
	a.AIChain = ai.NewChain(log, provs...)
	if a.AIChain.Empty() {
		log.Warn("aucun fournisseur d'IA configuré : /v1/ai/griot répondra 503")
	}
	var voice ai.VoiceProvider
	if cfg.Voice.Provider == "deepgram" && cfg.Voice.DeepgramKey != "" {
		voice = ai.NewDeepgram(cfg.Voice.DeepgramKey)
	}

	deps := &kit.Deps{DB: d, Guard: a.Guard, Limiter: a.limiter, IP: ip, Audit: auditLog, Storage: a.Storage,
		Idem: idempotency.Middleware(d), Log: log}

	bookings := &booking.Handlers{Deps: deps, Pay: paySvc, Mail: mailer}
	paySvc.OnPaid = bookings.OnPaid

	// --- routes ---
	root := httpx.NewRouter(log)
	root.GET("/health/live", func(w http.ResponseWriter, r *http.Request) error {
		return httpx.JSON(w, http.StatusOK, map[string]any{"status": "ok"})
	})
	root.GET("/health/ready", a.ready)

	v1 := root.Group("/v1", httpx.BodyLimit(cfg.MaxBodyBytes))
	v1.GET("/meta", func(w http.ResponseWriter, r *http.Request) error {
		var pn []string
		for _, p := range a.Pay.List() {
			pn = append(pn, p.Name())
		}
		return httpx.JSON(w, http.StatusOK, map[string]any{"name": "yonwa-api", "version": Version, "env": cfg.Env,
			"payment_providers": pn, "ai_providers": a.AIChain.Names(), "voice": voice != nil})
	})
	(&auth.Handlers{IdP: auth.NewSupabaseIdP(cfg.SupabaseURL, cfg.SupabaseAnonKey), Guard: a.Guard, DB: d, Limiter: a.limiter,
		Audit: auditLog, IP: ip, Redirects: cfg.OAuthRedirectAllowlist}).Routes(v1)
	(&catalog.Handlers{Deps: deps}).Routes(v1)
	bookings.Routes(v1)
	(&payments.Handlers{S: paySvc, Guard: a.Guard, Limiter: a.limiter, IP: ip, Idem: deps.Idem}).Routes(v1)
	(&messaging.Handlers{Deps: deps, Signer: signer}).Routes(v1)
	(&content.Handlers{Deps: deps}).Routes(v1)
	(&artisan.Handlers{Deps: deps}).Routes(v1)
	(&admin.Handlers{Deps: deps}).Routes(v1)
	(&ai.Handlers{Griot: ai.NewGriot(a.AIChain, d, cfg.AI.DailyQuotaPerUser), Voice: voice, DB: d, Guard: a.Guard, Limiter: a.limiter, IP: ip}).Routes(v1)

	// Le stockage reçoit des fichiers volumineux : pas de limite globale, chaque bucket a la sienne.
	st := root.Group("/v1", a.Guard.Authenticate(false))
	(&storage.Handlers{M: a.Storage, DB: d, Audit: auditLog}).Routes(st,
		httpx.RateLimit(a.limiter, ratelimit.Rule{Name: "upload", Limit: 30, Window: time.Minute, FailClosed: true}, httpx.ByUser(ip)))

	a.handler = root.Handler(
		httpx.RequestIDMiddleware(log),
		httpx.AccessLog(log),
		httpx.SecureHeaders(cfg.IsProd()),
		httpx.CORS(cfg.AllowedOrigins),
		httpx.RateLimit(a.limiter, ratelimit.Rule{Name: "global_ip", Limit: cfg.RateLimitIPRPM, Window: time.Minute}, httpx.ByIP(ip)),
		httpx.Timeout(cfg.RequestTimeout),
	)
	return a, nil
}

func (a *App) Handler() http.Handler { return a.handler }

func (a *App) ready(w http.ResponseWriter, r *http.Request) error {
	ctx, cancel := context.WithTimeout(r.Context(), 4*time.Second)
	defer cancel()
	checks := map[string]string{"database": "ok", "storage": "ok"}
	status := http.StatusOK
	if err := a.DB.Ping(ctx); err != nil {
		checks["database"] = "indisponible"
		status = http.StatusServiceUnavailable
	}
	if err := a.Storage.Ping(ctx); err != nil {
		// le stockage dégradé n'empêche pas de servir le reste de l'API
		checks["storage"] = "dégradé"
	}
	return httpx.JSON(w, status, map[string]any{"status": map[bool]string{true: "ready", false: "not_ready"}[status == http.StatusOK], "checks": checks})
}

// Run démarre le serveur et les tâches de fond ; retourne à l'arrêt (ctx annulé) après extinction propre.
func (a *App) Run(ctx context.Context) error {
	a.background(ctx)
	srv := &http.Server{
		Addr:              a.Cfg.Addr,
		Handler:           a.handler,
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       2 * time.Minute, // envois de fichiers
		IdleTimeout:       90 * time.Second,
		MaxHeaderBytes:    32 << 10,
	}
	errc := make(chan error, 1)
	go func() {
		a.Log.Info("API démarrée", "addr", a.Cfg.Addr, "env", a.Cfg.Env, "version", Version)
		errc <- srv.ListenAndServe()
	}()
	select {
	case err := <-errc:
		if !errors.Is(err, http.ErrServerClosed) {
			return err
		}
		return nil
	case <-ctx.Done():
	}
	a.Log.Info("arrêt en cours…")
	sctx, cancel := context.WithTimeout(context.Background(), 25*time.Second)
	defer cancel()
	err := srv.Shutdown(sctx)
	a.DB.Close()
	return err
}

// background lance les tâches périodiques (purges, expiration des paiements non finalisés).
func (a *App) background(ctx context.Context) {
	go a.memLim.Janitor(ctx, time.Minute)
	go a.pgLim.Janitor(ctx, 10*time.Minute)
	every := func(d time.Duration, f func()) {
		go func() {
			t := time.NewTicker(d)
			defer t.Stop()
			for {
				select {
				case <-ctx.Done():
					return
				case <-t.C:
					f()
				}
			}
		}()
	}
	every(15*time.Minute, func() { a.Guard.PurgeRevocations(ctx) })
	every(30*time.Minute, func() { idempotency.Purge(ctx, a.DB) })
	every(time.Minute, func() {
		var n int
		err := a.DB.Service().QueryRow(ctx, "select public.api_expire_pending_bookings($1::interval)", fmt.Sprintf("%d seconds", int(a.Cfg.Payment.PendingTTL.Seconds()))).Scan(&n)
		if err != nil {
			a.Log.Warn("expiration des réservations en attente", "err", err)
		} else if n > 0 {
			a.Log.Info("réservations en attente expirées", "n", n)
		}
	})
}

func buildPayments(cfg *config.Config, log *slog.Logger) *payments.Registry {
	reg := payments.NewRegistry(cfg.Payment.DefaultProvider)
	for _, n := range cfg.Payment.Providers {
		switch n {
		case "kkiapay":
			if cfg.Payment.KkiapayPublicKey == "" || cfg.Payment.KkiapayPrivate == "" {
				log.Warn("KKiaPay demandé mais clés absentes : fournisseur ignoré")
				continue
			}
			reg.Register(payments.NewKkiapay(cfg.Payment.KkiapayPublicKey, cfg.Payment.KkiapayPrivate, cfg.Payment.KkiapaySecret,
				cfg.Payment.KkiapayWebhook, cfg.Payment.KkiapaySandbox))
		case "simulated":
			if !cfg.Payment.SimulatedEnabled {
				log.Warn("paiement simulé présent dans PAYMENT_PROVIDERS mais PAYMENT_SIMULATED_ENABLED est faux : ignoré")
				continue
			}
			if cfg.IsProd() {
				log.Warn("PAIEMENT SIMULÉ ACTIF EN PRODUCTION : aucun argent réel n'est encaissé")
			}
			reg.Register(payments.Simulated{})
		}
	}
	return reg
}

func buildStorage(cfg *config.Config, log *slog.Logger) (*storage.Manager, error) {
	cache := map[string]storage.Provider{}
	get := func(name string) (storage.Provider, error) {
		if p, ok := cache[name]; ok {
			return p, nil
		}
		var p storage.Provider
		switch strings.ToLower(name) {
		case "supabase":
			p = storage.NewSupabase(cfg.SupabaseURL, cfg.SupabaseServiceKey)
		case "local":
			l, err := storage.NewLocal(cfg.Storage.LocalDir)
			if err != nil {
				return nil, err
			}
			p = l
		case "s3":
			s := cfg.Storage.S3
			x, err := storage.NewS3(storage.S3Options{Endpoint: s.Endpoint, Region: s.Region, AccessKeyID: s.AccessKeyID,
				SecretKey: s.SecretKey, PathStyle: s.PathStyle, PublicBase: s.PublicBase, BucketPrefix: s.BucketPrefix})
			if err != nil {
				return nil, fmt.Errorf("stockage S3 : %w", err)
			}
			p = x
		default:
			return nil, fmt.Errorf("pilote de stockage inconnu : %q", name)
		}
		cache[name] = p
		return p, nil
	}
	wrap := func(name string) (storage.Provider, error) {
		p, err := get(name)
		if err != nil {
			return nil, err
		}
		if m := cfg.Storage.MirrorDriver; m != "" && m != name {
			mp, err := get(m)
			if err != nil {
				return nil, err
			}
			return storage.NewReplicated(p, mp, log), nil
		}
		return p, nil
	}
	def, err := wrap(cfg.Storage.Driver)
	if err != nil {
		return nil, err
	}
	over := map[string]storage.Provider{}
	for bucket, drv := range cfg.Storage.BucketDrivers {
		p, err := wrap(drv)
		if err != nil {
			return nil, err
		}
		over[bucket] = p
	}
	return storage.NewManager(def, over, storage.DefaultPolicies()), nil
}
