package auth

import (
	"context"
	"encoding/json"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

// SupabaseIdP implémente IdentityProvider via l'API GoTrue de Supabase.
type SupabaseIdP struct {
	baseURL string
	anonKey string
	hc      *httpc.Client
}

func NewSupabaseIdP(baseURL, anonKey string) *SupabaseIdP {
	return &SupabaseIdP{baseURL: strings.TrimRight(baseURL, "/") + "/auth/v1", anonKey: anonKey,
		hc: httpc.New("supabase-auth", 15*time.Second)}
}

func (s *SupabaseIdP) headers(bearer string) map[string]string {
	h := map[string]string{"apikey": s.anonKey}
	if bearer != "" {
		h["Authorization"] = "Bearer " + bearer
	}
	return h
}

type gotrueError struct {
	Code      int    `json:"code"`
	ErrorCode string `json:"error_code"`
	Msg       string `json:"msg"`
	Message   string `json:"message"`
	Err       string `json:"error"`
	ErrDesc   string `json:"error_description"`
}

// mapError traduit une réponse GoTrue en erreur applicative propre.
func mapError(resp *httpc.Response, err error) error {
	if resp == nil {
		return apperr.Unavailable("Le service d'authentification est indisponible.").Wrap(err)
	}
	var ge gotrueError
	_ = json.Unmarshal(resp.Body, &ge)
	code := ge.ErrorCode
	if code == "" {
		code = ge.Err
	}
	switch code {
	case "invalid_credentials", "invalid_grant":
		return apperr.Unauthorized("E-mail ou mot de passe incorrect.")
	case "email_not_confirmed":
		return apperr.Forbidden("Confirme ton adresse e-mail avant de te connecter.")
	case "user_already_exists", "email_exists":
		return apperr.Conflict("Un compte existe déjà avec cette adresse e-mail.")
	case "weak_password":
		return apperr.BadRequest("Mot de passe trop faible.")
	case "validation_failed", "bad_json", "email_address_invalid":
		return apperr.BadRequest("Informations d'authentification invalides.")
	case "over_request_rate_limit", "over_email_send_rate_limit":
		return apperr.TooManyRequests(30 * time.Second)
	case "refresh_token_not_found", "refresh_token_already_used", "session_not_found":
		return apperr.Unauthorized("Session expirée. Reconnecte-toi.")
	case "signup_disabled":
		return apperr.Forbidden("Les inscriptions sont désactivées.")
	case "bad_id_token", "bad_oauth_callback", "provider_disabled":
		return apperr.Unauthorized("Connexion avec ce fournisseur impossible.")
	}
	switch {
	case resp.Status == http.StatusTooManyRequests:
		return apperr.TooManyRequests(30 * time.Second)
	case resp.Status >= 500:
		return apperr.Unavailable("Le service d'authentification est indisponible.").Wrap(err)
	case resp.Status == http.StatusUnauthorized || resp.Status == http.StatusForbidden:
		return apperr.Unauthorized("Authentification refusée.")
	}
	return apperr.BadRequest("Requête d'authentification refusée.")
}

func (s *SupabaseIdP) post(ctx context.Context, path string, bearer string, body any) (*httpc.Response, error) {
	resp, err := s.hc.PostJSON(ctx, s.baseURL+path, s.headers(bearer), body, false)
	if err != nil || !resp.OK() {
		return resp, mapError(resp, err)
	}
	return resp, nil
}

func decodeSession(resp *httpc.Response) (*Session, error) {
	var raw struct {
		Session
		AccessTokenAlt string `json:"-"`
	}
	if err := resp.JSON(&raw); err != nil || raw.AccessToken == "" {
		return nil, apperr.BadGateway("Réponse d'authentification invalide.").Wrap(err)
	}
	s := raw.Session
	if s.TokenType == "" {
		s.TokenType = "bearer"
	}
	if s.ExpiresAt == 0 && s.ExpiresIn > 0 {
		s.ExpiresAt = time.Now().Add(time.Duration(s.ExpiresIn) * time.Second).Unix()
	}
	return &s, nil
}

func (s *SupabaseIdP) SignUp(ctx context.Context, email, password string, meta map[string]any) (*SignUpResult, error) {
	resp, err := s.post(ctx, "/signup", "", map[string]any{"email": email, "password": password, "data": meta})
	if err != nil {
		return nil, err
	}
	// Avec confirmation d'e-mail : l'utilisateur est renvoyé à plat, sans session.
	var flat struct {
		ID          string `json:"id"`
		Email       string `json:"email"`
		AccessToken string `json:"access_token"`
		User        *User  `json:"user"`
	}
	if err := resp.JSON(&flat); err != nil {
		return nil, apperr.BadGateway("Réponse d'inscription invalide.").Wrap(err)
	}
	res := &SignUpResult{User: User{ID: flat.ID, Email: flat.Email}}
	if flat.User != nil {
		res.User = *flat.User
	}
	if flat.AccessToken != "" {
		sess, err := decodeSession(resp)
		if err != nil {
			return nil, err
		}
		res.Session = sess
	}
	if res.User.ID == "" {
		return nil, apperr.BadGateway("Réponse d'inscription invalide.")
	}
	return res, nil
}

func (s *SupabaseIdP) Login(ctx context.Context, email, password string) (*Session, error) {
	resp, err := s.post(ctx, "/token?grant_type=password", "", map[string]any{"email": email, "password": password})
	if err != nil {
		return nil, err
	}
	return decodeSession(resp)
}

func (s *SupabaseIdP) LoginWithIDToken(ctx context.Context, provider, idToken, accessToken, nonce string) (*Session, error) {
	body := map[string]any{"provider": provider, "id_token": idToken}
	if accessToken != "" {
		body["access_token"] = accessToken
	}
	if nonce != "" {
		body["nonce"] = nonce
	}
	resp, err := s.post(ctx, "/token?grant_type=id_token", "", body)
	if err != nil {
		return nil, err
	}
	return decodeSession(resp)
}

func (s *SupabaseIdP) Refresh(ctx context.Context, refreshToken string) (*Session, error) {
	resp, err := s.post(ctx, "/token?grant_type=refresh_token", "", map[string]any{"refresh_token": refreshToken})
	if err != nil {
		return nil, err
	}
	return decodeSession(resp)
}

func (s *SupabaseIdP) Logout(ctx context.Context, accessToken, scope string) error {
	if scope != "global" && scope != "others" {
		scope = "local"
	}
	_, err := s.post(ctx, "/logout?scope="+scope, accessToken, nil)
	return err
}

func (s *SupabaseIdP) Recover(ctx context.Context, email, redirectTo string) error {
	path := "/recover"
	if redirectTo != "" {
		path += "?redirect_to=" + url.QueryEscape(redirectTo)
	}
	_, err := s.post(ctx, path, "", map[string]any{"email": email})
	return err
}

func (s *SupabaseIdP) OAuthURL(provider, redirectTo string) string {
	q := url.Values{"provider": {provider}}
	if redirectTo != "" {
		q.Set("redirect_to", redirectTo)
	}
	return s.baseURL + "/authorize?" + q.Encode()
}
