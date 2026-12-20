package ai

import (
	"context"
	"errors"
	"log/slog"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

// Chain essaie les fournisseurs dans l'ordre configuré, chacun derrière son
// disjoncteur, et renvoie la première réponse exploitable.
type Chain struct {
	providers []Provider
	breakers  map[string]*resilience.Breaker
	Log       *slog.Logger
}

func NewChain(log *slog.Logger, providers ...Provider) *Chain {
	c := &Chain{providers: providers, breakers: map[string]*resilience.Breaker{}, Log: log}
	for _, p := range providers {
		c.breakers[p.Name()] = resilience.NewBreaker("ai-"+p.Name(), 4, 60*time.Second)
	}
	return c
}

func (c *Chain) Empty() bool { return len(c.providers) == 0 }

func (c *Chain) Names() []string {
	out := make([]string, len(c.providers))
	for i, p := range c.providers {
		out[i] = p.Name()
	}
	return out
}

// Result est la réponse brute du modèle et le fournisseur qui l'a produite.
type Result struct {
	Text     string
	Provider string
}

// Chat renvoie la première réponse non vide ; sinon l'ensemble des échecs.
func (c *Chain) Chat(ctx context.Context, req ChatRequest, run ToolRunner) (*Result, []*ProviderError) {
	var failures []*ProviderError
	for _, p := range c.providers {
		var text string
		err := c.breakers[p.Name()].Do(ctx, func(ctx context.Context) error {
			var e error
			text, e = p.Chat(ctx, req, run)
			// 4xx de configuration/requête : pas une panne du service
			var pe *ProviderError
			if errors.As(e, &pe) && (pe.Code == CodeRejected) {
				return resilience.Permanent{Err: e}
			}
			return e
		})
		if err == nil && text != "" {
			return &Result{Text: text, Provider: p.Name()}, failures
		}
		var pe *ProviderError
		switch {
		case errors.As(err, &pe):
		case errors.Is(err, resilience.ErrOpen):
			pe = &ProviderError{Provider: p.Name(), Code: CodeDown, Detail: "disjoncteur ouvert"}
		case err == nil:
			pe = &ProviderError{Provider: p.Name(), Code: CodeEmpty, Detail: "réponse vide"}
		default:
			pe = &ProviderError{Provider: p.Name(), Code: CodeDown, Detail: err.Error()}
		}
		failures = append(failures, pe)
		c.Log.Warn("fournisseur IA en échec", "provider", p.Name(), "code", pe.Code, "detail", pe.Detail)
	}
	return nil, failures
}
