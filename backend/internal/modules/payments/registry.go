package payments

import (
	"context"
	"errors"
	"fmt"
	"sync"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

// Registry référence les fournisseurs actifs, dans l'ordre de priorité.
type Registry struct {
	mu       sync.RWMutex
	order    []string
	byName   map[string]Provider
	breakers map[string]*resilience.Breaker
	def      string
}

func NewRegistry(defaultName string) *Registry {
	return &Registry{byName: map[string]Provider{}, breakers: map[string]*resilience.Breaker{}, def: defaultName}
}

func (r *Registry) Register(p Provider) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.order = append(r.order, p.Name())
	r.byName[p.Name()] = p
	r.breakers[p.Name()] = resilience.NewBreaker("pay-"+p.Name(), 4, 45_000_000_000)
}

func (r *Registry) Get(name string) (Provider, error) {
	r.mu.RLock()
	defer r.mu.RUnlock()
	p, ok := r.byName[name]
	if !ok {
		return nil, ErrUnknownProvider
	}
	return p, nil
}

func (r *Registry) List() []Provider {
	r.mu.RLock()
	defer r.mu.RUnlock()
	out := make([]Provider, 0, len(r.order))
	for _, n := range r.order {
		out = append(out, r.byName[n])
	}
	return out
}

func (r *Registry) Default() string {
	if r.def != "" {
		return r.def
	}
	r.mu.RLock()
	defer r.mu.RUnlock()
	if len(r.order) > 0 {
		return r.order[0]
	}
	return ""
}

// Init initialise un paiement. Si name est vide, essaie les fournisseurs dans
// l'ordre (le défaut d'abord) jusqu'à ce que l'un réponde : redondance entre
// agrégateurs. Si name est donné, aucun basculement n'a lieu.
func (r *Registry) Init(ctx context.Context, name string, req InitRequest) (Provider, *InitResult, error) {
	candidates := []string{name}
	if name == "" {
		candidates = r.failoverOrder()
	}
	if len(candidates) == 0 || candidates[0] == "" {
		return nil, nil, errors.New("aucun fournisseur de paiement actif")
	}
	var lastErr error
	for _, n := range candidates {
		p, err := r.Get(n)
		if err != nil {
			return nil, nil, err
		}
		var res *InitResult
		err = r.breakers[n].Do(ctx, func(ctx context.Context) error {
			var e error
			res, e = p.Init(ctx, req)
			return e
		})
		if err == nil {
			return p, res, nil
		}
		lastErr = fmt.Errorf("%s : %w", n, err)
		if resilience.IsPermanent(err) {
			return nil, nil, lastErr
		}
	}
	return nil, nil, lastErr
}

func (r *Registry) failoverOrder() []string {
	r.mu.RLock()
	defer r.mu.RUnlock()
	out := []string{}
	// "simulated" ne sert jamais de secours automatique à un vrai agrégateur.
	if _, ok := r.byName[r.def]; ok && r.def != "simulated" {
		out = append(out, r.def)
	}
	for _, n := range r.order {
		if n != r.def && n != "simulated" {
			out = append(out, n)
		}
	}
	if len(out) == 0 && r.def != "" {
		out = append(out, r.def)
	}
	return out
}

// Breaker expose l'état d'un fournisseur (supervision).
func (r *Registry) State(name string) string {
	r.mu.RLock()
	defer r.mu.RUnlock()
	if b, ok := r.breakers[name]; ok {
		return b.State()
	}
	return "unknown"
}
