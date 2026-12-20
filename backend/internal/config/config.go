// Package config charge et valide la configuration depuis l'environnement.
// Toute valeur manquante ou invalide est signalée au démarrage (fail fast),
// jamais à la première requête.
package config

import (
	"errors"
	"fmt"
	"net/url"
	"os"
	"strconv"
	"strings"
	"time"
)

type Config struct {
	Env       string // development | staging | production
	Addr      string
	PublicURL string
	LogLevel  string

	AllowedOrigins []string
	TrustedProxies []string // CIDR ou IP des reverse proxies de confiance
	RequestTimeout time.Duration
	MaxBodyBytes   int64

	DatabaseURL        string
	DatabaseReplicaURL string
	DBMaxConns         int32
	DBMinConns         int32
	DBExecMode         string // exec | simple | cache_statement
	AutoMigrate        bool

	SupabaseURL            string
	SupabaseAnonKey        string
	SupabaseServiceKey     string
	SupabaseJWTSecret      string
	SupabaseJWKSURL        string
	JWTIssuer              string
	JWTAudience            string
	AuthRoleCacheTTL       time.Duration
	OAuthRedirectAllowlist []string

	EncryptionKeys string
	SigningKeys    string

	RateLimitBackend string // memory | postgres | layered
	RateLimitIPRPM   int
	RateLimitUserRPM int

	Storage StorageConfig
	AI      AIConfig
	Voice   VoiceConfig
	Payment PaymentConfig
	Mail    MailConfig
}

type StorageConfig struct {
	Driver       string // supabase | s3 | local
	MirrorDriver string // "" = aucun miroir
	LocalDir     string
	S3           S3Config
	// Overrides : bucket -> pilote ("avatars=s3,video_immersive=s3")
	BucketDrivers map[string]string
}

type S3Config struct {
	Endpoint     string
	Region       string
	AccessKeyID  string
	SecretKey    string
	PathStyle    bool
	PublicBase   string
	BucketPrefix string
}

type AIConfig struct {
	Providers         []string // ordre de priorité
	MistralKey        string
	MistralModel      string
	GeminiKey         string
	GeminiModel       string
	DailyQuotaPerUser int
}

type VoiceConfig struct {
	Provider    string
	DeepgramKey string
}

type PaymentConfig struct {
	Providers        []string
	DefaultProvider  string
	SimulatedEnabled bool
	KkiapayPublicKey string
	KkiapayPrivate   string
	KkiapaySecret    string
	KkiapaySandbox   bool
	KkiapayWebhook   string
	PendingTTL       time.Duration
}

type MailConfig struct {
	Provider string
	APIKey   string
	From     string
	FromName string
}

func (c *Config) IsProd() bool { return c.Env == "production" }

// Load lit l'environnement.
func Load() (*Config, error) { return LoadFrom(os.Getenv) }

// LoadFrom permet d'injecter un environnement (tests).
func LoadFrom(get func(string) string) (*Config, error) {
	r := &reader{get: get}
	c := &Config{
		Env:       r.str("APP_ENV", "development"),
		Addr:      r.str("HTTP_ADDR", ":8080"),
		PublicURL: strings.TrimRight(r.str("PUBLIC_BASE_URL", ""), "/"),
		LogLevel:  r.str("LOG_LEVEL", "info"),

		AllowedOrigins: r.list("ALLOWED_ORIGINS"),
		TrustedProxies: r.list("TRUSTED_PROXIES"),
		RequestTimeout: r.dur("REQUEST_TIMEOUT", 30*time.Second),
		MaxBodyBytes:   r.int64("MAX_BODY_BYTES", 2<<20),

		DatabaseURL:        r.str("DATABASE_URL", ""),
		DatabaseReplicaURL: r.str("DATABASE_REPLICA_URL", ""),
		DBMaxConns:         int32(r.int("DB_MAX_CONNS", 20)),
		DBMinConns:         int32(r.int("DB_MIN_CONNS", 2)),
		DBExecMode:         r.str("DB_EXEC_MODE", "exec"),
		AutoMigrate:        r.bool("AUTO_MIGRATE", false),

		SupabaseURL:        strings.TrimRight(r.str("SUPABASE_URL", ""), "/"),
		SupabaseAnonKey:    r.str("SUPABASE_ANON_KEY", ""),
		SupabaseServiceKey: r.str("SUPABASE_SERVICE_ROLE_KEY", ""),
		SupabaseJWTSecret:  r.str("SUPABASE_JWT_SECRET", ""),
		SupabaseJWKSURL:    r.str("SUPABASE_JWKS_URL", ""),
		JWTIssuer:          r.str("JWT_ISSUER", ""),
		JWTAudience:        r.str("JWT_AUDIENCE", "authenticated"),
		AuthRoleCacheTTL:   r.dur("AUTH_ROLE_CACHE_TTL", 30*time.Second),

		OAuthRedirectAllowlist: r.list("OAUTH_REDIRECT_ALLOWLIST"),

		EncryptionKeys: r.str("ENCRYPTION_KEYS", ""),
		SigningKeys:    r.str("TOKEN_SIGNING_KEYS", ""),

		RateLimitBackend: r.str("RATE_LIMIT_BACKEND", "layered"),
		RateLimitIPRPM:   r.int("RATE_LIMIT_IP_RPM", 300),
		RateLimitUserRPM: r.int("RATE_LIMIT_USER_RPM", 600),

		Storage: StorageConfig{
			Driver:        r.str("STORAGE_DRIVER", "supabase"),
			MirrorDriver:  r.str("STORAGE_MIRROR_DRIVER", ""),
			LocalDir:      r.str("STORAGE_LOCAL_DIR", "./data/storage"),
			BucketDrivers: r.kv("STORAGE_BUCKET_DRIVERS"),
			S3: S3Config{
				Endpoint:     r.str("S3_ENDPOINT", ""),
				Region:       r.str("S3_REGION", "auto"),
				AccessKeyID:  r.str("S3_ACCESS_KEY_ID", ""),
				SecretKey:    r.str("S3_SECRET_ACCESS_KEY", ""),
				PathStyle:    r.bool("S3_PATH_STYLE", true),
				PublicBase:   strings.TrimRight(r.str("S3_PUBLIC_BASE_URL", ""), "/"),
				BucketPrefix: r.str("S3_BUCKET_PREFIX", ""),
			},
		},
		AI: AIConfig{
			Providers:         r.listDefault("AI_PROVIDERS", []string{"mistral", "gemini"}),
			MistralKey:        r.str("MISTRAL_API_KEY", ""),
			MistralModel:      r.str("MISTRAL_MODEL", "mistral-small-latest"),
			GeminiKey:         r.str("GEMINI_API_KEY", ""),
			GeminiModel:       r.str("GEMINI_MODEL", "gemini-2.0-flash"),
			DailyQuotaPerUser: r.int("AI_DAILY_QUOTA_PER_USER", 60),
		},
		Voice: VoiceConfig{
			Provider:    r.str("VOICE_PROVIDER", "deepgram"),
			DeepgramKey: r.str("DEEPGRAM_API_KEY", ""),
		},
		Payment: PaymentConfig{
			Providers:        r.listDefault("PAYMENT_PROVIDERS", []string{"kkiapay"}),
			DefaultProvider:  r.str("PAYMENT_DEFAULT_PROVIDER", ""),
			SimulatedEnabled: r.bool("PAYMENT_SIMULATED_ENABLED", false),
			KkiapayPublicKey: r.str("KKIAPAY_PUBLIC_KEY", ""),
			KkiapayPrivate:   r.str("KKIAPAY_PRIVATE_KEY", ""),
			KkiapaySecret:    r.str("KKIAPAY_SECRET", ""),
			KkiapaySandbox:   r.bool("KKIAPAY_SANDBOX", false),
			KkiapayWebhook:   r.str("KKIAPAY_WEBHOOK_SECRET", ""),
			PendingTTL:       r.dur("PAYMENT_PENDING_TTL", 15*time.Minute),
		},
		Mail: MailConfig{
			Provider: r.str("MAIL_PROVIDER", "resend"),
			APIKey:   r.str("RESEND_API_KEY", ""),
			From:     r.str("MAIL_FROM", ""),
			FromName: r.str("MAIL_FROM_NAME", "Yonwa"),
		},
	}
	if c.Payment.DefaultProvider == "" && len(c.Payment.Providers) > 0 {
		c.Payment.DefaultProvider = c.Payment.Providers[0]
	}
	if c.JWTIssuer == "" && c.SupabaseURL != "" {
		c.JWTIssuer = c.SupabaseURL + "/auth/v1"
	}
	if c.SupabaseJWKSURL == "" && c.SupabaseURL != "" {
		c.SupabaseJWKSURL = c.SupabaseURL + "/auth/v1/.well-known/jwks.json"
	}
	if err := c.validate(r.errs); err != nil {
		return nil, err
	}
	return c, nil
}

func (c *Config) validate(errs []string) error {
	add := func(format string, a ...any) { errs = append(errs, fmt.Sprintf(format, a...)) }
	switch c.Env {
	case "development", "staging", "production":
	default:
		add("APP_ENV doit valoir development, staging ou production (reçu %q)", c.Env)
	}
	if c.DatabaseURL == "" {
		add("DATABASE_URL est obligatoire")
	}
	if c.SupabaseURL == "" {
		add("SUPABASE_URL est obligatoire")
	} else if u, err := url.Parse(c.SupabaseURL); err != nil || u.Scheme == "" || u.Host == "" {
		add("SUPABASE_URL invalide")
	}
	if c.SupabaseServiceKey == "" {
		add("SUPABASE_SERVICE_ROLE_KEY est obligatoire")
	}
	if c.SupabaseJWTSecret == "" && c.SupabaseJWKSURL == "" {
		add("SUPABASE_JWT_SECRET ou SUPABASE_JWKS_URL est obligatoire pour valider les jetons")
	}
	if c.EncryptionKeys == "" {
		add("ENCRYPTION_KEYS est obligatoire (kid:base64 de 32 octets, séparés par des virgules)")
	}
	if c.SigningKeys == "" {
		add("TOKEN_SIGNING_KEYS est obligatoire (kid:base64 de 32 octets, séparés par des virgules)")
	}
	switch c.RateLimitBackend {
	case "memory", "postgres", "layered":
	default:
		add("RATE_LIMIT_BACKEND doit valoir memory, postgres ou layered")
	}
	switch c.DBExecMode {
	case "exec", "simple", "cache_statement":
	default:
		add("DB_EXEC_MODE doit valoir exec, simple ou cache_statement")
	}
	if c.IsProd() {
		if len(c.AllowedOrigins) == 0 {
			add("ALLOWED_ORIGINS est obligatoire en production")
		}
		for _, o := range c.AllowedOrigins {
			if o == "*" {
				add("ALLOWED_ORIGINS ne peut pas contenir * en production")
			}
		}
		if c.PublicURL == "" {
			add("PUBLIC_BASE_URL est obligatoire en production")
		}
	}
	if len(c.Payment.Providers) > 0 {
		known := map[string]bool{"kkiapay": true, "simulated": true}
		for _, p := range c.Payment.Providers {
			if !known[p] {
				add("PAYMENT_PROVIDERS : fournisseur inconnu %q", p)
			}
		}
	}
	if len(errs) > 0 {
		return errors.New("configuration invalide :\n - " + strings.Join(errs, "\n - "))
	}
	return nil
}

// ---------------------------------------------------------------------------

type reader struct {
	get  func(string) string
	errs []string
}

func (r *reader) str(key, def string) string {
	if v := strings.TrimSpace(r.get(key)); v != "" {
		return v
	}
	return def
}

func (r *reader) list(key string) []string { return r.listDefault(key, nil) }

func (r *reader) listDefault(key string, def []string) []string {
	v := strings.TrimSpace(r.get(key))
	if v == "" {
		return def
	}
	var out []string
	for _, p := range strings.Split(v, ",") {
		if p = strings.TrimSpace(p); p != "" {
			out = append(out, p)
		}
	}
	return out
}

func (r *reader) kv(key string) map[string]string {
	out := map[string]string{}
	for _, item := range r.list(key) {
		k, v, ok := strings.Cut(item, "=")
		if !ok || k == "" || v == "" {
			r.errs = append(r.errs, fmt.Sprintf("%s : entrée invalide %q (attendu bucket=pilote)", key, item))
			continue
		}
		out[strings.TrimSpace(k)] = strings.TrimSpace(v)
	}
	return out
}

func (r *reader) int(key string, def int) int {
	v := strings.TrimSpace(r.get(key))
	if v == "" {
		return def
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		r.errs = append(r.errs, fmt.Sprintf("%s : entier invalide %q", key, v))
		return def
	}
	return n
}

func (r *reader) int64(key string, def int64) int64 {
	v := strings.TrimSpace(r.get(key))
	if v == "" {
		return def
	}
	n, err := strconv.ParseInt(v, 10, 64)
	if err != nil {
		r.errs = append(r.errs, fmt.Sprintf("%s : entier invalide %q", key, v))
		return def
	}
	return n
}

func (r *reader) bool(key string, def bool) bool {
	v := strings.ToLower(strings.TrimSpace(r.get(key)))
	if v == "" {
		return def
	}
	switch v {
	case "1", "true", "yes", "on":
		return true
	case "0", "false", "no", "off":
		return false
	}
	r.errs = append(r.errs, fmt.Sprintf("%s : booléen invalide %q", key, v))
	return def
}

func (r *reader) dur(key string, def time.Duration) time.Duration {
	v := strings.TrimSpace(r.get(key))
	if v == "" {
		return def
	}
	d, err := time.ParseDuration(v)
	if err != nil {
		r.errs = append(r.errs, fmt.Sprintf("%s : durée invalide %q (ex. 30s)", key, v))
		return def
	}
	return d
}
