package auth

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rsa"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math/big"
	"net/http"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// Identity est le contenu utile d'un jeton d'accès validé.
type Identity struct {
	UserID    string
	Email     string
	SessionID string
	ExpiresAt time.Time
}

// Verifier valide les jetons d'accès Supabase : signature HS256 (secret
// partagé) ou asymétrique ES256/RS256 (clés JWKS publiées par Supabase),
// émetteur, audience, expiration, et rôle `authenticated` (les clés anon et
// service_role ne sont jamais acceptées comme identité utilisateur).
type Verifier struct {
	hmacSecret []byte
	issuer     string
	audience   string
	jwks       *jwksCache
	parser     *jwt.Parser
}

type VerifierOptions struct {
	HMACSecret string
	JWKSURL    string
	Issuer     string
	Audience   string
	HTTP       *http.Client
}

func NewVerifier(o VerifierOptions) *Verifier {
	v := &Verifier{hmacSecret: []byte(o.HMACSecret), issuer: o.Issuer, audience: o.Audience}
	if o.JWKSURL != "" {
		hc := o.HTTP
		if hc == nil {
			hc = &http.Client{Timeout: 8 * time.Second}
		}
		v.jwks = &jwksCache{url: o.JWKSURL, hc: hc, keys: map[string]any{}}
	}
	opts := []jwt.ParserOption{
		jwt.WithValidMethods([]string{"HS256", "ES256", "RS256"}),
		jwt.WithExpirationRequired(),
		jwt.WithLeeway(5 * time.Second),
	}
	if o.Issuer != "" {
		opts = append(opts, jwt.WithIssuer(o.Issuer))
	}
	if o.Audience != "" {
		opts = append(opts, jwt.WithAudience(o.Audience))
	}
	v.parser = jwt.NewParser(opts...)
	return v
}

var ErrInvalidToken = errors.New("jeton d'accès invalide")

type claims struct {
	jwt.RegisteredClaims
	Email     string `json:"email"`
	Role      string `json:"role"`
	SessionID string `json:"session_id"`
}

func (v *Verifier) Verify(ctx context.Context, token string) (*Identity, error) {
	var c claims
	_, err := v.parser.ParseWithClaims(token, &c, func(t *jwt.Token) (any, error) {
		switch t.Method.Alg() {
		case "HS256":
			if len(v.hmacSecret) == 0 {
				return nil, errors.New("HS256 non configuré")
			}
			return v.hmacSecret, nil
		default:
			kid, _ := t.Header["kid"].(string)
			if v.jwks == nil || kid == "" {
				return nil, errors.New("clé introuvable")
			}
			return v.jwks.key(ctx, kid)
		}
	})
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrInvalidToken, err)
	}
	if c.Role != "authenticated" || c.Subject == "" {
		return nil, ErrInvalidToken
	}
	id := &Identity{UserID: c.Subject, Email: c.Email, SessionID: c.SessionID}
	if c.ExpiresAt != nil {
		id.ExpiresAt = c.ExpiresAt.Time
	}
	return id, nil
}

// ---------------------------------------------------------------------------

type jwksCache struct {
	url string
	hc  *http.Client

	mu        sync.Mutex
	keys      map[string]any
	fetchedAt time.Time
}

const jwksMinRefresh = 60 * time.Second

func (c *jwksCache) key(ctx context.Context, kid string) (any, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if k, ok := c.keys[kid]; ok && time.Since(c.fetchedAt) < time.Hour {
		return k, nil
	}
	// clé inconnue ou cache périmé : rafraîchir, au plus une fois par minute
	if time.Since(c.fetchedAt) >= jwksMinRefresh || len(c.keys) == 0 {
		if err := c.refresh(ctx); err != nil && len(c.keys) == 0 {
			return nil, err
		}
	}
	if k, ok := c.keys[kid]; ok {
		return k, nil
	}
	return nil, errors.New("kid inconnu")
}

type jwk struct {
	Kty string `json:"kty"`
	Kid string `json:"kid"`
	Crv string `json:"crv"`
	X   string `json:"x"`
	Y   string `json:"y"`
	N   string `json:"n"`
	E   string `json:"e"`
}

func (c *jwksCache) refresh(ctx context.Context) error {
	c.fetchedAt = time.Now() // évite les rafales en cas d'échec
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.url, nil)
	if err != nil {
		return err
	}
	res, err := c.hc.Do(req)
	if err != nil {
		return err
	}
	defer res.Body.Close()
	if res.StatusCode != http.StatusOK {
		return fmt.Errorf("JWKS : statut %d", res.StatusCode)
	}
	var set struct {
		Keys []jwk `json:"keys"`
	}
	if err := json.NewDecoder(io.LimitReader(res.Body, 1<<20)).Decode(&set); err != nil {
		return err
	}
	keys := map[string]any{}
	for _, k := range set.Keys {
		if pub, err := k.public(); err == nil && k.Kid != "" {
			keys[k.Kid] = pub
		}
	}
	if len(keys) > 0 {
		c.keys = keys
	}
	return nil
}

func (k jwk) public() (any, error) {
	b64 := base64.RawURLEncoding
	switch k.Kty {
	case "EC":
		if k.Crv != "P-256" {
			return nil, errors.New("courbe non prise en charge")
		}
		x, err1 := b64.DecodeString(k.X)
		y, err2 := b64.DecodeString(k.Y)
		if err1 != nil || err2 != nil {
			return nil, errors.New("coordonnées invalides")
		}
		pub := &ecdsa.PublicKey{Curve: elliptic.P256(), X: new(big.Int).SetBytes(x), Y: new(big.Int).SetBytes(y)}
		if !pub.Curve.IsOnCurve(pub.X, pub.Y) {
			return nil, errors.New("point hors courbe")
		}
		return pub, nil
	case "RSA":
		n, err1 := b64.DecodeString(k.N)
		e, err2 := b64.DecodeString(k.E)
		if err1 != nil || err2 != nil {
			return nil, errors.New("clé RSA invalide")
		}
		return &rsa.PublicKey{N: new(big.Int).SetBytes(n), E: int(new(big.Int).SetBytes(e).Int64())}, nil
	}
	return nil, errors.New("type de clé non pris en charge")
}
