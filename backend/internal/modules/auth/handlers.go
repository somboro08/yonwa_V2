package auth

import (
	"context"
	"encoding/json"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/audit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
)

type Handlers struct {
	IdP       IdentityProvider
	Guard     *Guard
	DB        *db.DB
	Limiter   ratelimit.Limiter
	Audit     *audit.Logger
	IP        *httpx.ClientIP
	Redirects []string // préfixes d'URL de redirection autorisés
}

var (
	ruleAuthIP    = ratelimit.Rule{Name: "auth_ip", Limit: 20, Window: time.Minute, FailClosed: true}
	ruleAuthEmail = ratelimit.Rule{Name: "auth_email", Limit: 8, Window: 10 * time.Minute, FailClosed: true}
)

// Routes monte /auth/* sur le routeur donné (préfixe /v1 déjà appliqué).
func (h *Handlers) Routes(r *httpx.Router) {
	byIP := httpx.RateLimit(h.Limiter, ruleAuthIP, httpx.ByIP(h.IP))
	a := r.Group("/auth", byIP)
	a.POST("/signup", h.signup)
	a.POST("/login", h.login)
	a.POST("/google", h.google)
	a.POST("/refresh", h.refresh)
	a.POST("/password/recover", h.recover)
	a.GET("/oauth/{provider}", h.oauthURL)

	authed := r.Group("/auth", h.Guard.Authenticate(false))
	authed.GET("/me", h.me)
	authed.POST("/logout", h.logout)
}

func (h *Handlers) emailLimit(ctx context.Context, email string) error {
	res, err := h.Limiter.Allow(ctx, "email:"+seal.HashHex(strings.ToLower(email)), ruleAuthEmail)
	if err != nil {
		return apperr.Unavailable("").Wrap(err)
	}
	if !res.Allowed {
		return apperr.TooManyRequests(res.RetryAfter)
	}
	return nil
}

type credentials struct {
	Email       string `json:"email"`
	Password    string `json:"password"`
	DisplayName string `json:"display_name"`
}

func (h *Handlers) signup(w http.ResponseWriter, r *http.Request) error {
	var in credentials
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	in.Email = strings.ToLower(strings.TrimSpace(in.Email))
	v := httpx.NewValidator()
	v.Email("email", in.Email)
	v.Check(len(in.Password) >= 8 && len(in.Password) <= 72, "password", "Entre 8 et 72 caractères.")
	v.Check(len([]rune(in.DisplayName)) <= 80, "display_name", "80 caractères maximum.")
	if err := v.Err(); err != nil {
		return err
	}
	if err := h.emailLimit(r.Context(), in.Email); err != nil {
		return err
	}
	name := strings.TrimSpace(in.DisplayName)
	if name == "" {
		name = strings.SplitN(in.Email, "@", 2)[0]
	}
	res, err := h.IdP.SignUp(r.Context(), in.Email, in.Password, map[string]any{"display_name": name})
	if err != nil {
		return err
	}
	// Le statut artisan ne se déclare jamais à l'inscription : il découle d'une
	// candidature validée par l'administration.
	_, _ = h.DB.Service().Exec(r.Context(), "select public.upsert_profile($1::uuid, $2, $3, false)", res.User.ID, in.Email, name)
	h.Audit.RecordAs(r.Context(), res.User.ID, h.IP.Resolve(r), httpx.RequestID(r.Context()), "auth.signup", "user", res.User.ID, nil)
	out := map[string]any{"user": res.User, "email_confirmation_required": res.Session == nil}
	if res.Session != nil {
		out["session"] = res.Session
	}
	return httpx.JSON(w, http.StatusCreated, out)
}

func (h *Handlers) login(w http.ResponseWriter, r *http.Request) error {
	var in credentials
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	in.Email = strings.ToLower(strings.TrimSpace(in.Email))
	v := httpx.NewValidator()
	v.Email("email", in.Email)
	v.Required("password", in.Password)
	if err := v.Err(); err != nil {
		return err
	}
	if err := h.emailLimit(r.Context(), in.Email); err != nil {
		return err
	}
	sess, err := h.IdP.Login(r.Context(), in.Email, in.Password)
	if err != nil {
		h.Audit.RecordAs(r.Context(), "", h.IP.Resolve(r), httpx.RequestID(r.Context()), "auth.login_failed", "email", seal.HashHex(in.Email)[:16], nil)
		return err
	}
	return h.sessionResponse(w, r, sess, "auth.login")
}

func (h *Handlers) google(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		IDToken     string `json:"id_token"`
		AccessToken string `json:"access_token"`
		Nonce       string `json:"nonce"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	if in.IDToken == "" {
		return apperr.Validation(map[string]string{"id_token": "Champ obligatoire."})
	}
	sess, err := h.IdP.LoginWithIDToken(r.Context(), "google", in.IDToken, in.AccessToken, in.Nonce)
	if err != nil {
		return err
	}
	return h.sessionResponse(w, r, sess, "auth.login_google")
}

func (h *Handlers) refresh(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		RefreshToken string `json:"refresh_token"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	if len(in.RefreshToken) < 8 {
		return apperr.Validation(map[string]string{"refresh_token": "Champ obligatoire."})
	}
	// Rotation et détection de réutilisation : assurées par l'IdP.
	sess, err := h.IdP.Refresh(r.Context(), in.RefreshToken)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"session": sess})
}

// sessionResponse complète la session avec le profil (créé si absent).
func (h *Handlers) sessionResponse(w http.ResponseWriter, r *http.Request, sess *Session, action string) error {
	var u struct {
		ID    string         `json:"id"`
		Email string         `json:"email"`
		Meta  map[string]any `json:"user_metadata"`
	}
	_ = json.Unmarshal(sess.User, &u)
	var profile json.RawMessage
	if u.ID != "" {
		name := ""
		if n, ok := u.Meta["full_name"].(string); ok {
			name = n
		} else if n, ok := u.Meta["display_name"].(string); ok {
			name = n
		}
		if name == "" {
			name = strings.SplitN(u.Email, "@", 2)[0]
		}
		_, _ = h.DB.Service().Exec(r.Context(), "select public.upsert_profile($1::uuid, $2, $3, false)", u.ID, u.Email, name)
		profile, _ = db.Row(r.Context(), h.DB.Service(), "select id, display_name, email, avatar_url, phone, bio, is_artisan, is_admin from public.profiles where id = $1::uuid", u.ID)
		h.Audit.RecordAs(r.Context(), u.ID, h.IP.Resolve(r), httpx.RequestID(r.Context()), action, "user", u.ID, nil)
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"session": sess, "profile": profile})
}

func (h *Handlers) recover(w http.ResponseWriter, r *http.Request) error {
	var in struct {
		Email      string `json:"email"`
		RedirectTo string `json:"redirect_to"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	in.Email = strings.ToLower(strings.TrimSpace(in.Email))
	v := httpx.NewValidator()
	v.Email("email", in.Email)
	if err := v.Err(); err != nil {
		return err
	}
	redirect, err := h.checkRedirect(in.RedirectTo)
	if err != nil {
		return err
	}
	if err := h.emailLimit(r.Context(), in.Email); err != nil {
		return err
	}
	// Réponse identique que le compte existe ou non (pas d'énumération).
	if err := h.IdP.Recover(r.Context(), in.Email, redirect); err != nil {
		if ae := apperr.From(err); ae.Status >= 500 || ae.Status == http.StatusTooManyRequests {
			return err
		}
	}
	return httpx.JSON(w, http.StatusAccepted, map[string]any{"message": "Si un compte existe, un e-mail de réinitialisation vient d'être envoyé."})
}

func (h *Handlers) checkRedirect(raw string) (string, error) {
	if raw == "" {
		return "", nil
	}
	u, err := url.Parse(raw)
	if err != nil || u.Host == "" && u.Scheme == "" {
		return "", apperr.BadRequest("redirect_to invalide.")
	}
	for _, allowed := range h.Redirects {
		if strings.HasPrefix(raw, allowed) {
			return raw, nil
		}
	}
	return "", apperr.BadRequest("redirect_to non autorisé.")
}

func (h *Handlers) oauthURL(w http.ResponseWriter, r *http.Request) error {
	provider := r.PathValue("provider")
	if provider != "google" {
		return apperr.NotFound("Fournisseur inconnu.")
	}
	redirect, err := h.checkRedirect(r.URL.Query().Get("redirect_to"))
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]string{"url": h.IdP.OAuthURL(provider, redirect)})
}

func (h *Handlers) me(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	var profile json.RawMessage
	err = h.DB.AsUser(r.Context(), p.UserID, func(tx db.Q) error {
		var e error
		profile, e = db.Row(r.Context(), tx, "select id, display_name, email, avatar_url, phone, bio, is_artisan, is_admin, created_at from public.profiles where id = $1::uuid", p.UserID)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{
		"user":    map[string]any{"id": p.UserID, "email": p.Email},
		"profile": profile,
		"roles":   map[string]bool{"admin": p.IsAdmin, "artisan": p.IsArtisan},
		"session": map[string]any{"expires_at": p.ExpiresAt.Unix()},
	})
}

func (h *Handlers) logout(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	var in struct {
		Scope string `json:"scope"`
	}
	_ = httpx.DecodeJSON(r, &in) // corps facultatif
	// Révocation locale immédiate (toutes instances), puis côté IdP en meilleur effort.
	if err := h.Guard.Revoke(r.Context(), p.SessionID, p.UserID, p.ExpiresAt); err != nil {
		return apperr.Unavailable("").Wrap(err)
	}
	if err := h.IdP.Logout(r.Context(), p.Token, in.Scope); err != nil {
		httpx.Logger(r.Context()).Warn("logout IdP en échec (session déjà révoquée localement)", "err", err)
	}
	h.Audit.Record(r, "auth.logout", "user", p.UserID, nil)
	return httpx.NoContent(w)
}
