// Package auth : identité, sessions et autorisations.
//
// Le fournisseur d'identité est abstrait (IdentityProvider). L'implémentation
// fournie s'appuie sur Supabase Auth (GoTrue) ; en changer revient à écrire un
// autre adaptateur, sans toucher aux handlers ni au reste de l'API.
package auth

import (
	"context"
	"encoding/json"
)

// Session est la réponse d'authentification relayée au client.
type Session struct {
	AccessToken  string          `json:"access_token"`
	RefreshToken string          `json:"refresh_token"`
	TokenType    string          `json:"token_type"`
	ExpiresIn    int             `json:"expires_in"`
	ExpiresAt    int64           `json:"expires_at"`
	User         json.RawMessage `json:"user,omitempty"`
}

// User est la vue minimale de l'utilisateur côté IdP.
type User struct {
	ID    string `json:"id"`
	Email string `json:"email"`
}

// SignUpResult : Session est nil quand une confirmation d'e-mail est requise.
type SignUpResult struct {
	User    User
	Session *Session
}

type IdentityProvider interface {
	SignUp(ctx context.Context, email, password string, meta map[string]any) (*SignUpResult, error)
	Login(ctx context.Context, email, password string) (*Session, error)
	LoginWithIDToken(ctx context.Context, provider, idToken, accessToken, nonce string) (*Session, error)
	Refresh(ctx context.Context, refreshToken string) (*Session, error)
	// Logout révoque la session côté IdP (scope : global | local | others).
	Logout(ctx context.Context, accessToken, scope string) error
	Recover(ctx context.Context, email, redirectTo string) error
	OAuthURL(provider, redirectTo string) string
}
