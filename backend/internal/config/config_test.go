package config

import (
	"strings"
	"testing"
)

func env(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

func devEnv() map[string]string {
	k := "k1:MDEyMzQ1Njc4OTAxMjM0NTY3ODkwMTIzNDU2Nzg5MDE="
	return map[string]string{"DATABASE_URL": "postgres://x", "SUPABASE_URL": "https://x.supabase.co", "SUPABASE_SERVICE_ROLE_KEY": "k",
		"SUPABASE_JWT_SECRET": "s", "ENCRYPTION_KEYS": k, "TOKEN_SIGNING_KEYS": k}
}

func TestDevDefaults(t *testing.T) {
	c, err := LoadFrom(env(devEnv()))
	if err != nil {
		t.Fatal(err)
	}
	if c.IsProd() || c.Addr != ":8080" {
		t.Fatalf("%+v", c)
	}
}

func TestProdRequiresSecrets(t *testing.T) {
	_, err := LoadFrom(env(map[string]string{"APP_ENV": "production", "DATABASE_URL": "postgres://x"}))
	if err == nil {
		t.Fatal("la production doit exiger les secrets")
	}
	for _, want := range []string{"ENCRYPTION_KEYS", "TOKEN_SIGNING_KEYS", "SUPABASE_URL"} {
		if !strings.Contains(err.Error(), want) {
			t.Errorf("l'erreur devrait citer %s : %v", want, err)
		}
	}
}

func TestMissingDatabase(t *testing.T) {
	if _, err := LoadFrom(env(nil)); err == nil {
		t.Fatal("DATABASE_URL est obligatoire")
	}
}
