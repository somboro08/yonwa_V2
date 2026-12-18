// Package resilience fournit les briques de tolérance aux pannes utilisées par
// tous les adaptateurs externes : nouvelles tentatives avec backoff exponentiel
// et gigue, disjoncteur (circuit breaker) et chaîne de secours (failover).
package resilience

import (
	"context"
	"errors"
	"math/rand/v2"
	"sync"
	"time"
)

// Permanent marque une erreur à ne pas rejouer ni compter comme panne du
// fournisseur (ex. 400 renvoyé par le fournisseur, entrée invalide).
type Permanent struct{ Err error }

func (p Permanent) Error() string { return p.Err.Error() }
func (p Permanent) Unwrap() error { return p.Err }

func IsPermanent(err error) bool {
	var p Permanent
	return errors.As(err, &p)
}

type RetryPolicy struct {
	Attempts int
	Base     time.Duration
	Max      time.Duration
}

var DefaultRetry = RetryPolicy{Attempts: 3, Base: 150 * time.Millisecond, Max: 2 * time.Second}

// Retry exécute fn jusqu'à Attempts fois. Les erreurs Permanent et l'annulation
// du contexte interrompent immédiatement.
func Retry(ctx context.Context, p RetryPolicy, fn func(ctx context.Context) error) error {
	if p.Attempts < 1 {
		p.Attempts = 1
	}
	var err error
	for attempt := 0; attempt < p.Attempts; attempt++ {
		if err = fn(ctx); err == nil || IsPermanent(err) || ctx.Err() != nil {
			return err
		}
		if attempt == p.Attempts-1 {
			break
		}
		delay := p.Base << attempt
		if delay > p.Max || delay <= 0 {
			delay = p.Max
		}
		// gigue "full jitter" : [delay/2, delay]
		delay = delay/2 + time.Duration(rand.Int64N(int64(delay/2)+1))
		t := time.NewTimer(delay)
		select {
		case <-ctx.Done():
			t.Stop()
			return ctx.Err()
		case <-t.C:
		}
	}
	return err
}

// ErrOpen est renvoyée quand le disjoncteur refuse l'appel.
var ErrOpen = errors.New("disjoncteur ouvert")

type state int

const (
	closed state = iota
	open
	halfOpen
)

// Breaker ouvre après Threshold échecs consécutifs et laisse passer un appel
// d'essai après OpenFor.
type Breaker struct {
	Name      string
	Threshold int
	OpenFor   time.Duration

	mu       sync.Mutex
	st       state
	failures int
	openedAt time.Time
	probing  bool
	now      func() time.Time
}

func NewBreaker(name string, threshold int, openFor time.Duration) *Breaker {
	if threshold < 1 {
		threshold = 5
	}
	if openFor <= 0 {
		openFor = 30 * time.Second
	}
	return &Breaker{Name: name, Threshold: threshold, OpenFor: openFor, now: time.Now}
}

// Do exécute fn si le disjoncteur le permet. Les erreurs Permanent et
// l'annulation de contexte ne comptent pas comme pannes.
func (b *Breaker) Do(ctx context.Context, fn func(ctx context.Context) error) error {
	if err := b.before(); err != nil {
		return err
	}
	err := fn(ctx)
	b.after(err, ctx)
	return err
}

func (b *Breaker) before() error {
	b.mu.Lock()
	defer b.mu.Unlock()
	switch b.st {
	case open:
		if b.now().Sub(b.openedAt) < b.OpenFor {
			return ErrOpen
		}
		b.st, b.probing = halfOpen, true
		return nil
	case halfOpen:
		if b.probing {
			return ErrOpen
		}
		b.probing = true
	}
	return nil
}

func (b *Breaker) after(err error, ctx context.Context) {
	b.mu.Lock()
	defer b.mu.Unlock()
	failure := err != nil && !IsPermanent(err) && ctx.Err() == nil
	if !failure {
		b.st, b.failures, b.probing = closed, 0, false
		return
	}
	b.failures++
	if b.st == halfOpen || b.failures >= b.Threshold {
		b.st, b.openedAt, b.probing = open, b.now(), false
	}
}

// State expose l'état pour la supervision.
func (b *Breaker) State() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	switch b.st {
	case open:
		if b.now().Sub(b.openedAt) >= b.OpenFor {
			return "half-open"
		}
		return "open"
	case halfOpen:
		return "half-open"
	}
	return "closed"
}
