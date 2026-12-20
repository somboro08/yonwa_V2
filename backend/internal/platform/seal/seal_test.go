package seal

import (
	"strings"
	"testing"
	"time"
)

func ring(t *testing.T, spec string) *Keyring {
	t.Helper()
	r, err := ParseKeyring(spec)
	if err != nil {
		t.Fatal(err)
	}
	return r
}

func TestEncryptDecryptAAD(t *testing.T) {
	r := ring(t, "k1:"+GenerateKey())
	enc, err := r.Encrypt("secret", "tbl:1")
	if err != nil || !IsEncrypted(enc) || strings.Contains(enc, "secret") {
		t.Fatalf("chiffrement invalide : %v %q", err, enc)
	}
	if got, err := r.Decrypt(enc, "tbl:1"); err != nil || got != "secret" {
		t.Fatalf("déchiffrement : %q %v", got, err)
	}
	if _, err := r.Decrypt(enc, "tbl:2"); err == nil {
		t.Fatal("un AAD différent doit échouer")
	}
	enc2, _ := r.Encrypt("secret", "tbl:1")
	if enc == enc2 {
		t.Fatal("le nonce doit être aléatoire")
	}
}

func TestKeyRotation(t *testing.T) {
	k1, k2 := GenerateKey(), GenerateKey()
	old := ring(t, "k1:"+k1)
	enc, _ := old.Encrypt("x", "a")
	rotated := ring(t, "k2:"+k2+",k1:"+k1) // la première clé chiffre, les autres déchiffrent encore
	if rotated.ActiveKID() != "k2" {
		t.Fatalf("clé active = %s", rotated.ActiveKID())
	}
	if got, err := rotated.Decrypt(enc, "a"); err != nil || got != "x" {
		t.Fatalf("ancienne clé non déchiffrable : %v", err)
	}
	if _, err := ring(t, "k2:"+k2).Decrypt(enc, "a"); err == nil {
		t.Fatal("sans l'ancienne clé le déchiffrement doit échouer")
	}
}

func TestKeyringRejectsBadKeys(t *testing.T) {
	for _, spec := range []string{"", "k1", "k1:abcd", "k1:!!!"} {
		if _, err := ParseKeyring(spec); err == nil {
			t.Errorf("spec %q aurait dû être refusée", spec)
		}
	}
}

func TestSigner(t *testing.T) {
	now := time.Date(2026, 12, 20, 10, 0, 0, 0, time.UTC)
	s := NewSigner(ring(t, "s1:"+GenerateKey())).WithClock(func() time.Time { return now })
	tok, _, err := s.Sign("stream", "user-1", time.Minute, map[string]string{"c": "42"})
	if err != nil {
		t.Fatal(err)
	}
	c, err := s.Verify(tok, "stream")
	if err != nil || c.Subject != "user-1" {
		t.Fatalf("jeton valide refusé : %v", err)
	}
	if _, err := s.Verify(tok, "autre"); err == nil {
		t.Fatal("mauvaise audience acceptée")
	}
	parts := strings.Split(tok, ".")
	parts[2] = parts[2][:len(parts[2])-2] + "AA"
	if _, err := s.Verify(strings.Join(parts, "."), "stream"); err == nil {
		t.Fatal("jeton altéré accepté")
	}
	late := s.WithClock(func() time.Time { return now.Add(2 * time.Minute) })
	if _, err := late.Verify(tok, "stream"); err == nil {
		t.Fatal("jeton expiré accepté")
	}
	if _, err := s.Verify("garbage", "stream"); err == nil {
		t.Fatal("jeton invalide accepté")
	}
}

func TestHelpers(t *testing.T) {
	if len(RandomToken(32)) < 32 || RandomToken(16) == RandomToken(16) {
		t.Fatal("RandomToken")
	}
	for i := 0; i < 200; i++ {
		if n := RandomIntn(7); n < 0 || n >= 7 {
			t.Fatalf("RandomIntn hors bornes : %d", n)
		}
	}
	if !EqualConstTime("a", "a") || EqualConstTime("a", "b") {
		t.Fatal("EqualConstTime")
	}
}
