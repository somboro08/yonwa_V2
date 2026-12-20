// Package ratelimit limite le débit par clé (IP, utilisateur, route sensible).
//
// Trois stratégies derrière la même interface :
//   - Memory   : seau à jetons local (rapide, par instance) ;
//   - Postgres : fenêtre fixe partagée entre tous les réplicas ;
//   - Layered  : mémoire d'abord (absorbe les rafales sans toucher la base),
//     puis PostgreSQL pour la limite globale ; si la base est indisponible on
//     retombe sur la limite locale (ou on refuse si la règle est FailClosed).
package ratelimit

import (
	"context"
	"log/slog"
	"math"
	"sync"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Rule décrit une limite : Limit requêtes par Window.
type Rule struct {
	Name       string
	Limit      int
	Window     time.Duration
	FailClosed bool // refuser si le magasin partagé est indisponible
}

type Result struct {
	Allowed    bool
	Limit      int
	Remaining  int
	RetryAfter time.Duration
	ResetAt    time.Time
}

type Limiter interface {
	Allow(ctx context.Context, key string, rule Rule) (Result, error)
}

// ---------------------------------------------------------------------------
// Mémoire : seau à jetons

type bucket struct {
	tokens float64
	last   time.Time
}

type Memory struct {
	mu      sync.Mutex
	buckets map[string]*bucket
	now     func() time.Time
}

func NewMemory() *Memory { return &Memory{buckets: map[string]*bucket{}, now: time.Now} }

func (m *Memory) Allow(_ context.Context, key string, rule Rule) (Result, error) {
	now := m.now()
	rate := float64(rule.Limit) / rule.Window.Seconds() // jetons / seconde
	id := rule.Name + "|" + key

	m.mu.Lock()
	defer m.mu.Unlock()
	b, ok := m.buckets[id]
	if !ok {
		b = &bucket{tokens: float64(rule.Limit), last: now}
		m.buckets[id] = b
	}
	b.tokens = math.Min(float64(rule.Limit), b.tokens+now.Sub(b.last).Seconds()*rate)
	b.last = now

	res := Result{Limit: rule.Limit}
	if b.tokens >= 1 {
		b.tokens--
		res.Allowed = true
		res.Remaining = int(b.tokens)
		res.ResetAt = now.Add(time.Duration((float64(rule.Limit) - b.tokens) / rate * float64(time.Second)))
		return res, nil
	}
	wait := time.Duration((1 - b.tokens) / rate * float64(time.Second))
	res.RetryAfter = wait
	res.ResetAt = now.Add(wait)
	return res, nil
}

// Janitor supprime périodiquement les seaux inactifs ; s'arrête avec ctx.
func (m *Memory) Janitor(ctx context.Context, every time.Duration) {
	t := time.NewTicker(every)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case now := <-t.C:
			m.mu.Lock()
			for id, b := range m.buckets {
				if now.Sub(b.last) > 15*time.Minute {
					delete(m.buckets, id)
				}
			}
			m.mu.Unlock()
		}
	}
}

// Len est utilisé par les tests.
func (m *Memory) Len() int {
	m.mu.Lock()
	defer m.mu.Unlock()
	return len(m.buckets)
}

// ---------------------------------------------------------------------------
// PostgreSQL : fenêtre fixe partagée

type Postgres struct {
	pool *pgxpool.Pool
	now  func() time.Time
}

func NewPostgres(pool *pgxpool.Pool) *Postgres { return &Postgres{pool: pool, now: time.Now} }

func (p *Postgres) Allow(ctx context.Context, key string, rule Rule) (Result, error) {
	now := p.now()
	window := now.Truncate(rule.Window)
	var count int
	err := p.pool.QueryRow(ctx, `
		insert into public.api_rate_limits as r (key, window_start, count)
		values ($1, $2, 1)
		on conflict (key) do update set
			count = case when r.window_start = excluded.window_start then r.count + 1 else 1 end,
			window_start = excluded.window_start
		returning count`, rule.Name+"|"+key, window).Scan(&count)
	if err != nil {
		return Result{}, err
	}
	reset := window.Add(rule.Window)
	res := Result{Limit: rule.Limit, ResetAt: reset, Allowed: count <= rule.Limit}
	if res.Allowed {
		res.Remaining = rule.Limit - count
	} else {
		res.RetryAfter = reset.Sub(now)
	}
	return res, nil
}

// Purge supprime les fenêtres expirées.
func (p *Postgres) Purge(ctx context.Context) error {
	_, err := p.pool.Exec(ctx, "delete from public.api_rate_limits where window_start < now() - interval '1 day'")
	return err
}

// Janitor purge périodiquement ; s'arrête avec ctx.
func (p *Postgres) Janitor(ctx context.Context, every time.Duration) {
	t := time.NewTicker(every)
	defer t.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-t.C:
			_ = p.Purge(ctx)
		}
	}
}

// ---------------------------------------------------------------------------
// Combinaison

type Layered struct {
	Local  Limiter
	Shared Limiter
	Log    *slog.Logger
}

func (l *Layered) Allow(ctx context.Context, key string, rule Rule) (Result, error) {
	local, err := l.Local.Allow(ctx, key, rule)
	if err != nil || !local.Allowed {
		return local, err
	}
	shared, err := l.Shared.Allow(ctx, key, rule)
	if err != nil {
		if l.Log != nil {
			l.Log.Warn("rate limit partagé indisponible, repli sur la limite locale", "rule", rule.Name, "err", err)
		}
		if rule.FailClosed {
			return Result{Limit: rule.Limit, RetryAfter: 5 * time.Second}, err
		}
		return local, nil
	}
	return shared, nil
}
