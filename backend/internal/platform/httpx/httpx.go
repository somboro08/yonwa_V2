// Package httpx contient le routeur, les middlewares et les helpers de
// réponse. Les handlers renvoient une erreur ; un point unique la convertit en
// réponse JSON stable `{"error","code","details","request_id"}`.
package httpx

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/netip"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
)

type HandlerFunc func(http.ResponseWriter, *http.Request) error
type Middleware func(HandlerFunc) HandlerFunc

// ---------------------------------------------------------------------------
// Contexte

type ctxKey int

const (
	keyRequestID ctxKey = iota
	keyPrincipal
	keyLogger
)

// Principal est l'identité authentifiée d'une requête.
type Principal struct {
	UserID    string
	Email     string
	SessionID string
	Token     string // jeton d'accès brut (rare : déconnexion côté IdP)
	IsAdmin   bool
	IsArtisan bool
	ExpiresAt time.Time
}

func WithPrincipal(ctx context.Context, p *Principal) context.Context {
	return context.WithValue(ctx, keyPrincipal, p)
}

// PrincipalFrom renvoie l'identité ou nil.
func PrincipalFrom(ctx context.Context) *Principal {
	p, _ := ctx.Value(keyPrincipal).(*Principal)
	return p
}

// MustPrincipal renvoie l'identité ou une erreur 401.
func MustPrincipal(r *http.Request) (*Principal, error) {
	if p := PrincipalFrom(r.Context()); p != nil {
		return p, nil
	}
	return nil, apperr.Unauthorized("")
}

func RequestID(ctx context.Context) string {
	id, _ := ctx.Value(keyRequestID).(string)
	return id
}

func Logger(ctx context.Context) *slog.Logger {
	if l, ok := ctx.Value(keyLogger).(*slog.Logger); ok {
		return l
	}
	return slog.Default()
}

// ---------------------------------------------------------------------------
// Routeur

type Router struct {
	mux    *http.ServeMux
	prefix string
	mw     []Middleware
	log    *slog.Logger
}

func NewRouter(log *slog.Logger) *Router {
	return &Router{mux: http.NewServeMux(), log: log}
}

// Group crée un sous-routeur avec préfixe et middlewares supplémentaires.
func (r *Router) Group(prefix string, mws ...Middleware) *Router {
	return &Router{mux: r.mux, prefix: r.prefix + prefix, mw: append(append([]Middleware{}, r.mw...), mws...), log: r.log}
}

func (r *Router) Use(mws ...Middleware) { r.mw = append(r.mw, mws...) }

func (r *Router) Handle(method, path string, h HandlerFunc, mws ...Middleware) {
	all := append(append([]Middleware{}, r.mw...), mws...)
	for i := len(all) - 1; i >= 0; i-- {
		h = all[i](h)
	}
	pattern := method + " " + r.prefix + path
	r.mux.Handle(pattern, adapt(h, r.log))
}

func (r *Router) GET(path string, h HandlerFunc, mws ...Middleware) { r.Handle("GET", path, h, mws...) }
func (r *Router) POST(path string, h HandlerFunc, mws ...Middleware) {
	r.Handle("POST", path, h, mws...)
}
func (r *Router) PUT(path string, h HandlerFunc, mws ...Middleware) { r.Handle("PUT", path, h, mws...) }
func (r *Router) PATCH(path string, h HandlerFunc, mws ...Middleware) {
	r.Handle("PATCH", path, h, mws...)
}
func (r *Router) DELETE(path string, h HandlerFunc, mws ...Middleware) {
	r.Handle("DELETE", path, h, mws...)
}

// Handler renvoie le http.Handler racine (avec 404/405 JSON, préflight CORS et récupération de panique).
func (r *Router) Handler(global ...Middleware) http.Handler {
	// Fallback pour les routes inconnues : même format d'erreur.
	notFound := func(w http.ResponseWriter, req *http.Request) error {
		_, pattern := r.mux.Handler(req)
		if pattern == "" {
			return apperr.NotFound("Route inconnue.")
		}
		return nil
	}
	var root HandlerFunc = func(w http.ResponseWriter, req *http.Request) error {
		h, pattern := r.mux.Handler(req)
		if pattern == "" {
			// ServeMux a déjà décidé 404 ou 405 : on le reflète en JSON.
			rec := &probeWriter{header: http.Header{}}
			h.ServeHTTP(rec, req)
			if rec.status == http.StatusMethodNotAllowed {
				if allow := rec.header.Get("Allow"); allow != "" {
					w.Header().Set("Allow", allow)
				}
				return apperr.New(http.StatusMethodNotAllowed, "method_not_allowed", "Méthode non autorisée.")
			}
			return notFound(w, req)
		}
		// ServeMux renseigne les valeurs de chemin ({id}) uniquement dans ServeHTTP.
		r.mux.ServeHTTP(w, req)
		return nil
	}
	for i := len(global) - 1; i >= 0; i-- {
		root = global[i](root)
	}
	return Recover(r.log, adapt(root, r.log))
}

type probeWriter struct {
	header http.Header
	status int
}

func (p *probeWriter) Header() http.Header         { return p.header }
func (p *probeWriter) Write(b []byte) (int, error) { return len(b), nil }
func (p *probeWriter) WriteHeader(s int)           { p.status = s }

func adapt(h HandlerFunc, log *slog.Logger) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, req *http.Request) {
		if err := h(w, req); err != nil {
			WriteError(w, req, err)
		}
	})
}

// ---------------------------------------------------------------------------
// Réponses

// JSON écrit une réponse JSON.
func JSON(w http.ResponseWriter, status int, v any) error {
	var buf bytes.Buffer
	enc := json.NewEncoder(&buf)
	enc.SetEscapeHTML(false)
	if err := enc.Encode(v); err != nil {
		return err
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_, err := w.Write(buf.Bytes())
	return err
}

// Raw écrit un JSON déjà sérialisé (résultat des requêtes SQL).
func Raw(w http.ResponseWriter, status int, raw json.RawMessage) error {
	if len(raw) == 0 {
		raw = json.RawMessage("null")
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_, err := w.Write(raw)
	return err
}

// NoContent répond 204.
func NoContent(w http.ResponseWriter) error {
	w.WriteHeader(http.StatusNoContent)
	return nil
}

type errorBody struct {
	Error     string `json:"error"`
	Code      string `json:"code"`
	Details   any    `json:"details,omitempty"`
	RequestID string `json:"request_id,omitempty"`
}

// WriteError convertit n'importe quelle erreur en réponse JSON sûre.
func WriteError(w http.ResponseWriter, r *http.Request, err error) {
	ae := apperr.From(err)
	rid := RequestID(r.Context())
	log := Logger(r.Context())
	switch {
	case ae.Status >= 500:
		log.Error("requête en erreur", "status", ae.Status, "code", ae.Code, "err", ae.Err, "request_id", rid)
	case ae.Status == http.StatusTooManyRequests || ae.Status == http.StatusUnauthorized || ae.Status == http.StatusForbidden:
		log.Info("requête refusée", "status", ae.Status, "code", ae.Code, "cause", ae.Err, "request_id", rid)
	}
	if ae.RetryAfter > 0 {
		w.Header().Set("Retry-After", strconv.Itoa(int(ae.RetryAfter.Seconds())+1))
	}
	if ae.Status == http.StatusUnauthorized {
		w.Header().Set("WWW-Authenticate", `Bearer realm="yonwa"`)
	}
	_ = JSON(w, ae.Status, errorBody{Error: ae.Message, Code: ae.Code, Details: ae.Details, RequestID: rid})
}

// ---------------------------------------------------------------------------
// Décodage

// DecodeJSON lit un corps JSON strict (un seul document, types vérifiés).
func DecodeJSON(r *http.Request, v any) error {
	if ct := r.Header.Get("Content-Type"); ct != "" && !strings.HasPrefix(strings.ToLower(ct), "application/json") {
		return apperr.New(http.StatusUnsupportedMediaType, "unsupported_media_type", "Content-Type application/json requis.")
	}
	dec := json.NewDecoder(r.Body)
	if err := dec.Decode(v); err != nil {
		if errors.Is(err, io.EOF) {
			return apperr.BadRequest("Corps de requête manquant.")
		}
		var mbe *http.MaxBytesError
		if errors.As(err, &mbe) {
			return apperr.PayloadTooLarge("Requête trop volumineuse.")
		}
		return apperr.BadRequest("Corps de requête JSON invalide.").Wrap(err)
	}
	if dec.More() {
		return apperr.BadRequest("Le corps doit contenir un seul document JSON.")
	}
	return nil
}

var uuidRe = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$`)

func IsUUID(s string) bool { return uuidRe.MatchString(s) }

// PathUUID lit un paramètre de chemin UUID.
func PathUUID(r *http.Request, name string) (string, error) {
	v := r.PathValue(name)
	if !IsUUID(v) {
		return "", apperr.BadRequest("Identifiant invalide : " + name + ".")
	}
	return strings.ToLower(v), nil
}

// QueryInt lit un entier borné.
func QueryInt(r *http.Request, name string, def, min, max int) int {
	v := r.URL.Query().Get(name)
	if v == "" {
		return def
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		return def
	}
	if n < min {
		return min
	}
	if n > max {
		return max
	}
	return n
}

// Page lit limit/offset.
func Page(r *http.Request, defLimit, maxLimit int) (limit, offset int) {
	return QueryInt(r, "limit", defLimit, 1, maxLimit), QueryInt(r, "offset", 0, 0, 1_000_000)
}

// ---------------------------------------------------------------------------
// Validation

type Validator struct{ fields map[string]string }

func NewValidator() *Validator { return &Validator{fields: map[string]string{}} }

func (v *Validator) Check(ok bool, field, msg string) {
	if !ok {
		if _, dup := v.fields[field]; !dup {
			v.fields[field] = msg
		}
	}
}
func (v *Validator) Required(field, value string) {
	v.Check(strings.TrimSpace(value) != "", field, "Champ obligatoire.")
}
func (v *Validator) Len(field, value string, min, max int) {
	n := len([]rune(strings.TrimSpace(value)))
	v.Check(n >= min && n <= max, field, fmt.Sprintf("Entre %d et %d caractères.", min, max))
}
func (v *Validator) UUID(field, value string) { v.Check(IsUUID(value), field, "Identifiant invalide.") }
func (v *Validator) Err() error {
	if len(v.fields) == 0 {
		return nil
	}
	return apperr.Validation(v.fields)
}

var emailRe = regexp.MustCompile(`^[^\s@]+@[^\s@]+\.[^\s@]{2,}$`)

func (v *Validator) Email(field, value string) {
	v.Check(len(value) <= 254 && emailRe.MatchString(value), field, "Adresse e-mail invalide.")
}

// ---------------------------------------------------------------------------
// Middlewares

var reqIDRe = regexp.MustCompile(`^[A-Za-z0-9._-]{8,64}$`)

func RequestIDMiddleware(log *slog.Logger) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			id := r.Header.Get("X-Request-Id")
			if !reqIDRe.MatchString(id) {
				id = seal.RandomToken(9)
			}
			w.Header().Set("X-Request-Id", id)
			ctx := context.WithValue(r.Context(), keyRequestID, id)
			ctx = context.WithValue(ctx, keyLogger, log.With("request_id", id))
			return next(w, r.WithContext(ctx))
		}
	}
}

// Recover transforme une panique en réponse 500 propre.
func Recover(log *slog.Logger, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		defer func() {
			if rec := recover(); rec != nil {
				if rec == http.ErrAbortHandler {
					panic(rec)
				}
				log.Error("panique dans un handler", "panic", fmt.Sprint(rec), "path", r.URL.Path)
				WriteError(w, r, apperr.Internal(fmt.Errorf("panic: %v", rec)))
			}
		}()
		next.ServeHTTP(w, r)
	})
}

type statusWriter struct {
	http.ResponseWriter
	status int
	bytes  int
}

func (s *statusWriter) WriteHeader(code int) {
	if s.status == 0 {
		s.status = code
	}
	s.ResponseWriter.WriteHeader(code)
}
func (s *statusWriter) Write(b []byte) (int, error) {
	if s.status == 0 {
		s.status = http.StatusOK
	}
	n, err := s.ResponseWriter.Write(b)
	s.bytes += n
	return n, err
}
func (s *statusWriter) Flush() {
	if f, ok := s.ResponseWriter.(http.Flusher); ok {
		f.Flush()
	}
}
func (s *statusWriter) Unwrap() http.ResponseWriter { return s.ResponseWriter }

func AccessLog(log *slog.Logger) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			start := time.Now()
			sw := &statusWriter{ResponseWriter: w}
			err := next(sw, r)
			var cause error
			if err != nil {
				var ae *apperr.Error
				if errors.As(err, &ae) && ae.Err != nil {
					cause = ae.Err
				}
				WriteError(sw, r, err)
				err = nil
			}
			attrs := []any{"method", r.Method, "path", r.URL.Path, "status", sw.status, "bytes", sw.bytes,
				"ms", time.Since(start).Milliseconds(), "request_id", RequestID(r.Context())}
			if p := PrincipalFrom(r.Context()); p != nil {
				attrs = append(attrs, "user", p.UserID)
			}
			if cause != nil {
				attrs = append(attrs, "cause", cause.Error())
			}
			if sw.status >= 500 {
				log.Warn("http", attrs...)
			} else {
				log.Info("http", attrs...)
			}
			return nil
		}
	}
}

func SecureHeaders(hsts bool) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			h := w.Header()
			h.Set("X-Content-Type-Options", "nosniff")
			h.Set("X-Frame-Options", "DENY")
			h.Set("Referrer-Policy", "no-referrer")
			h.Set("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'")
			h.Set("Cross-Origin-Resource-Policy", "same-site")
			h.Set("Cache-Control", "no-store")
			if hsts {
				h.Set("Strict-Transport-Security", "max-age=63072000; includeSubDomains")
			}
			return next(w, r)
		}
	}
}

// CORS autorise uniquement les origines listées. Les clients mobiles
// n'envoient pas d'en-tête Origin et ne sont donc pas concernés.
func CORS(allowed []string) Middleware {
	set := map[string]bool{}
	for _, o := range allowed {
		set[strings.ToLower(strings.TrimRight(o, "/"))] = true
	}
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			origin := strings.ToLower(r.Header.Get("Origin"))
			if origin != "" {
				w.Header().Add("Vary", "Origin")
				if set[origin] || set["*"] {
					h := w.Header()
					h.Set("Access-Control-Allow-Origin", r.Header.Get("Origin"))
					h.Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
					h.Set("Access-Control-Allow-Headers", "Authorization, Content-Type, Idempotency-Key, X-Request-Id")
					h.Set("Access-Control-Expose-Headers", "X-Request-Id, Retry-After, RateLimit-Limit, RateLimit-Remaining, RateLimit-Reset")
					h.Set("Access-Control-Max-Age", "600")
				} else if r.Method == http.MethodOptions {
					return apperr.Forbidden("Origine non autorisée.")
				}
			}
			if r.Method == http.MethodOptions && origin != "" {
				w.WriteHeader(http.StatusNoContent)
				return nil
			}
			return next(w, r)
		}
	}
}

func Timeout(d time.Duration) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			// Les flux SSE gèrent leur propre durée de vie.
			if strings.Contains(r.Header.Get("Accept"), "text/event-stream") {
				return next(w, r)
			}
			ctx, cancel := context.WithTimeout(r.Context(), d)
			defer cancel()
			return next(w, r.WithContext(ctx))
		}
	}
}

func BodyLimit(n int64) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			if r.ContentLength > n {
				return apperr.PayloadTooLarge("Requête trop volumineuse.")
			}
			r.Body = http.MaxBytesReader(w, r.Body, n)
			return next(w, r)
		}
	}
}

// ---------------------------------------------------------------------------
// Rate limiting & IP

// ClientIP résout l'adresse du client en ne faisant confiance à X-Forwarded-For
// que si la connexion provient d'un proxy de confiance.
type ClientIP struct{ trusted []netip.Prefix }

func NewClientIP(trusted []string) (*ClientIP, error) {
	c := &ClientIP{}
	for _, t := range trusted {
		if p, err := netip.ParsePrefix(t); err == nil {
			c.trusted = append(c.trusted, p)
			continue
		}
		a, err := netip.ParseAddr(t)
		if err != nil {
			return nil, fmt.Errorf("proxy de confiance invalide %q", t)
		}
		c.trusted = append(c.trusted, netip.PrefixFrom(a, a.BitLen()))
	}
	return c, nil
}

func (c *ClientIP) isTrusted(a netip.Addr) bool {
	for _, p := range c.trusted {
		if p.Contains(a) {
			return true
		}
	}
	return false
}

func (c *ClientIP) Resolve(r *http.Request) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		host = r.RemoteAddr
	}
	addr, err := netip.ParseAddr(host)
	if err != nil {
		return host
	}
	if !c.isTrusted(addr.Unmap()) {
		return addr.Unmap().String()
	}
	// remonter la chaîne X-Forwarded-For en sautant les proxies de confiance
	parts := strings.Split(strings.Join(r.Header.Values("X-Forwarded-For"), ","), ",")
	for i := len(parts) - 1; i >= 0; i-- {
		a, err := netip.ParseAddr(strings.TrimSpace(parts[i]))
		if err != nil {
			continue
		}
		if !c.isTrusted(a.Unmap()) {
			return a.Unmap().String()
		}
	}
	return addr.Unmap().String()
}

// KeyFunc détermine la clé de limitation d'une requête.
type KeyFunc func(*http.Request) string

func RateLimit(l ratelimit.Limiter, rule ratelimit.Rule, key KeyFunc) Middleware {
	return func(next HandlerFunc) HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			res, err := l.Allow(r.Context(), key(r), rule)
			if err != nil && !rule.FailClosed {
				Logger(r.Context()).Warn("rate limiter en erreur", "rule", rule.Name, "err", err)
			}
			h := w.Header()
			h.Set("RateLimit-Limit", strconv.Itoa(res.Limit))
			h.Set("RateLimit-Remaining", strconv.Itoa(res.Remaining))
			if !res.ResetAt.IsZero() {
				h.Set("RateLimit-Reset", strconv.Itoa(int(time.Until(res.ResetAt).Seconds())+1))
			}
			if err != nil && rule.FailClosed {
				return apperr.Unavailable("").Wrap(err)
			}
			if !res.Allowed {
				return apperr.TooManyRequests(res.RetryAfter)
			}
			return next(w, r)
		}
	}
}

// ByIP limite par adresse client.
func ByIP(ip *ClientIP) KeyFunc { return func(r *http.Request) string { return "ip:" + ip.Resolve(r) } }

// ByUser limite par utilisateur authentifié (repli sur l'IP).
func ByUser(ip *ClientIP) KeyFunc {
	return func(r *http.Request) string {
		if p := PrincipalFrom(r.Context()); p != nil {
			return "user:" + p.UserID
		}
		return "ip:" + ip.Resolve(r)
	}
}
