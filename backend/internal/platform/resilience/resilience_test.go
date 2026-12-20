package resilience

import (
	"context"
	"errors"
	"testing"
	"time"
)

func TestRetry(t *testing.T) {
	n := 0
	err := Retry(context.Background(), RetryPolicy{Attempts: 3, Base: time.Millisecond, Max: 2 * time.Millisecond}, func(context.Context) error {
		n++
		if n < 3 {
			return errors.New("transitoire")
		}
		return nil
	})
	if err != nil || n != 3 {
		t.Fatalf("n=%d err=%v", n, err)
	}
	n = 0
	err = Retry(context.Background(), RetryPolicy{Attempts: 5, Base: time.Millisecond}, func(context.Context) error {
		n++
		return Permanent{Err: errors.New("définitif")}
	})
	if err == nil || n != 1 {
		t.Fatalf("une erreur permanente ne se rejoue pas (n=%d)", n)
	}
}

func TestBreaker(t *testing.T) {
	b := NewBreaker("t", 2, 50*time.Millisecond)
	ctx := context.Background()
	fail := func(context.Context) error { return errors.New("panne") }
	_ = b.Do(ctx, fail)
	_ = b.Do(ctx, fail)
	called := false
	err := b.Do(ctx, func(context.Context) error { called = true; return nil })
	if !errors.Is(err, ErrOpen) || called {
		t.Fatalf("le disjoncteur devrait être ouvert : %v", err)
	}
	time.Sleep(60 * time.Millisecond)
	if err := b.Do(ctx, func(context.Context) error { return nil }); err != nil {
		t.Fatalf("semi-ouvert : une sonde réussie doit refermer : %v", err)
	}
	if b.State() != "closed" {
		t.Fatalf("état = %s", b.State())
	}
}
