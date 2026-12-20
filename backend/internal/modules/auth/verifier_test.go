package auth

import (
	"context"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

func mint(t *testing.T, secret string, mut func(m jwt.MapClaims)) string {
	t.Helper()
	m := jwt.MapClaims{"sub": "11111111-1111-1111-1111-111111111111", "email": "a@b.co", "role": "authenticated",
		"aud": "authenticated", "exp": time.Now().Add(time.Hour).Unix(), "session_id": "s1"}
	if mut != nil {
		mut(m)
	}
	s, err := jwt.NewWithClaims(jwt.SigningMethodHS256, m).SignedString([]byte(secret))
	if err != nil {
		t.Fatal(err)
	}
	return s
}

func TestVerifierHS256(t *testing.T) {
	const secret = "test-secret-test-secret-test-secret-32"
	v := NewVerifier(VerifierOptions{HMACSecret: secret, Audience: "authenticated"})
	ctx := context.Background()

	if id, err := v.Verify(ctx, mint(t, secret, nil)); err != nil || id.UserID == "" || id.SessionID != "s1" {
		t.Fatalf("jeton valide refusé : %v", err)
	}
	bad := map[string]string{
		"mauvais secret": mint(t, "autre-secret-autre-secret-autre-1234", nil),
		"expiré":         mint(t, secret, func(m jwt.MapClaims) { m["exp"] = time.Now().Add(-time.Hour).Unix() }),
		"rôle anon":      mint(t, secret, func(m jwt.MapClaims) { m["role"] = "anon" }),
		"service_role":   mint(t, secret, func(m jwt.MapClaims) { m["role"] = "service_role" }),
		"mauvaise aud":   mint(t, secret, func(m jwt.MapClaims) { m["aud"] = "autre" }),
		"sans sub":       mint(t, secret, func(m jwt.MapClaims) { delete(m, "sub") }),
		"vide":           "",
		"alg none":       "eyJhbGciOiJub25lIiwidHlwIjoiSldUIn0.eyJzdWIiOiJ4Iiwicm9sZSI6ImF1dGhlbnRpY2F0ZWQifQ.",
	}
	for name, tok := range bad {
		if _, err := v.Verify(ctx, tok); err == nil {
			t.Errorf("%s : le jeton aurait dû être refusé", name)
		}
	}
}
