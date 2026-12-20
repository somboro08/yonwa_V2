package ai

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"testing"
)

type fake struct {
	name string
	text string
	err  error
	n    int
}

func (f *fake) Name() string { return f.name }
func (f *fake) Chat(context.Context, ChatRequest, ToolRunner) (string, error) {
	f.n++
	return f.text, f.err
}

func TestChainFailover(t *testing.T) {
	log := slog.New(slog.NewTextHandler(io.Discard, nil))
	down := &fake{name: "a", err: &ProviderError{Provider: "a", Status: 503, Code: CodeDown}}
	ok := &fake{name: "b", text: "bonjour"}
	c := NewChain(log, down, ok)
	res, fails := c.Chat(context.Background(), ChatRequest{}, nil)
	if res == nil || res.Provider != "b" || res.Text != "bonjour" || len(fails) != 1 || fails[0].Provider != "a" {
		t.Fatalf("repli attendu sur b : %+v %+v", res, fails)
	}
	// le disjoncteur de a s'ouvre après 4 pannes : plus d'appel
	for i := 0; i < 6; i++ {
		c.Chat(context.Background(), ChatRequest{}, nil)
	}
	if down.n > 4 {
		t.Fatalf("le disjoncteur n'a pas protégé le fournisseur en panne (%d appels)", down.n)
	}
}

func TestChainAllFail(t *testing.T) {
	log := slog.New(slog.NewTextHandler(io.Discard, nil))
	c := NewChain(log, &fake{name: "a", err: errors.New("boom")}, &fake{name: "b"})
	res, fails := c.Chat(context.Background(), ChatRequest{}, nil)
	if res != nil || len(fails) != 2 {
		t.Fatalf("res=%+v fails=%d", res, len(fails))
	}
	if fails[1].Code != CodeEmpty {
		t.Fatalf("réponse vide mal qualifiée : %s", fails[1].Code)
	}
}
