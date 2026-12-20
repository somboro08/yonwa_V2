package ratelimit

import (
	"context"
	"testing"
	"time"
)

func TestMemoryTokenBucket(t *testing.T) {
	now := time.Now()
	m := NewMemory()
	m.now = func() time.Time { return now }
	rule := Rule{Name: "t", Limit: 3, Window: time.Minute}
	ctx := context.Background()
	for i := 0; i < 3; i++ {
		if r, _ := m.Allow(ctx, "k", rule); !r.Allowed {
			t.Fatalf("requête %d refusée", i)
		}
	}
	r, _ := m.Allow(ctx, "k", rule)
	if r.Allowed || r.RetryAfter <= 0 {
		t.Fatalf("la 4e requête doit être refusée avec Retry-After : %+v", r)
	}
	if r, _ := m.Allow(ctx, "autre", rule); !r.Allowed {
		t.Fatal("les clés sont indépendantes")
	}
	now = now.Add(21 * time.Second) // 1 jeton recréé (3/min = 1 toutes les 20 s)
	if r, _ := m.Allow(ctx, "k", rule); !r.Allowed {
		t.Fatal("le jeton aurait dû être rechargé")
	}
	if r, _ := m.Allow(ctx, "k", rule); r.Allowed {
		t.Fatal("un seul jeton rechargé")
	}
}
