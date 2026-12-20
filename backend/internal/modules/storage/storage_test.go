package storage

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"os"
	"path/filepath"
	"testing"
	"time"
)

// Vecteur officiel de la documentation AWS (« Authenticating Requests: Using Query Parameters »).
func TestS3PresignAWSVector(t *testing.T) {
	s, err := NewS3(S3Options{Endpoint: "https://examplebucket.s3.amazonaws.com", Region: "us-east-1",
		AccessKeyID: "AKIAIOSFODNN7EXAMPLE", SecretKey: "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"})
	if err != nil {
		t.Fatal(err)
	}
	at := time.Date(2013, 5, 24, 0, 0, 0, 0, time.UTC)
	u := s.presign("GET", "examplebucket.s3.amazonaws.com", "/test.txt", nil, 86400*time.Second, at)
	const want = "X-Amz-Signature=aeeed9bbccd4d02ee5c0109b86d86835f995330da4c265957d157751f604d404"
	if !contains(u, want) {
		t.Fatalf("signature SigV4 différente du vecteur AWS :\n%s", u)
	}
}

func contains(s, sub string) bool {
	for i := 0; i+len(sub) <= len(s); i++ {
		if s[i:i+len(sub)] == sub {
			return true
		}
	}
	return false
}

func TestLocalRoundTripAndTraversal(t *testing.T) {
	root := filepath.Join(t.TempDir(), "root")
	l, err := NewLocal(root)
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := l.Put(ctx, "avatars", "u1/a.png", []byte("data"), "image/png", false); err != nil {
		t.Fatal(err)
	}
	if err := l.Put(ctx, "avatars", "u1/a.png", []byte("x"), "image/png", false); err == nil {
		t.Fatal("écrasement sans upsert accepté")
	}
	b, info, err := l.Get(ctx, "avatars", "u1/a.png")
	if err != nil || string(b) != "data" || info.Size != 4 {
		t.Fatalf("get : %q %+v %v", b, info, err)
	}
	// les clés hostiles sont confinées dans le dossier du bucket, jamais en dehors de la racine
	for _, key := range []string{"../x", "a/../../x", "/etc/passwd"} {
		if err := l.Put(ctx, "avatars", key, []byte("x"), "text/plain", true); err != nil {
			continue
		}
		if _, err := os.Stat(filepath.Join(root, "..", "x")); err == nil {
			t.Fatalf("clé %q : écriture hors de la racine", key)
		}
		if _, err := os.Stat("/etc/passwd.tmp"); err == nil {
			t.Fatal("écriture dans /etc")
		}
	}
	if err := l.Delete(ctx, "avatars", "u1/a.png"); err != nil {
		t.Fatal(err)
	}
	if _, _, err := l.Get(ctx, "avatars", "u1/a.png"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("attendu ErrNotFound, obtenu %v", err)
	}
}

func TestReplicatedFallbackAndMirror(t *testing.T) {
	a, _ := NewLocal(t.TempDir())
	b, _ := NewLocal(t.TempDir())
	r := NewReplicated(a, b, slog.New(slog.NewTextHandler(io.Discard, nil)))
	ctx := context.Background()
	if err := r.Put(ctx, "bk", "k.txt", []byte("v"), "text/plain", true); err != nil {
		t.Fatal(err)
	}
	// la copie miroir est asynchrone
	deadline := time.Now().Add(2 * time.Second)
	for {
		if _, _, err := b.Get(ctx, "bk", "k.txt"); err == nil {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("le miroir n'a pas reçu l'objet")
		}
		time.Sleep(20 * time.Millisecond)
	}
	// perte de l'objet côté primaire : lecture de secours depuis le miroir
	_ = a.Delete(ctx, "bk", "k.txt")
	if got, _, err := r.Get(ctx, "bk", "k.txt"); err != nil || string(got) != "v" {
		t.Fatalf("repli de lecture : %q %v", got, err)
	}
}
