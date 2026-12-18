package ai

import (
	"context"
	"fmt"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

// VoiceProvider délivre un jeton court pour la reconnaissance vocale côté client :
// la clé du fournisseur ne quitte jamais le serveur.
type VoiceProvider interface {
	Name() string
	Token(ctx context.Context) (token string, expiresIn int, err error)
}

type Deepgram struct {
	APIKey  string
	BaseURL string
	TTL     int
	hc      *httpc.Client
}

func NewDeepgram(key string) *Deepgram {
	return &Deepgram{APIKey: key, BaseURL: "https://api.deepgram.com", TTL: 60, hc: httpc.New("deepgram", 10*time.Second)}
}

func (d *Deepgram) Name() string { return "deepgram" }

func (d *Deepgram) Token(ctx context.Context) (string, int, error) {
	resp, err := d.hc.PostJSON(ctx, d.BaseURL+"/v1/auth/grant", map[string]string{"Authorization": "Token " + d.APIKey},
		map[string]int{"ttl_seconds": d.TTL}, true)
	if err != nil {
		return "", 0, err
	}
	if !resp.OK() {
		return "", 0, fmt.Errorf("deepgram : statut %d", resp.Status)
	}
	var out struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := resp.JSON(&out); err != nil || out.AccessToken == "" {
		return "", 0, fmt.Errorf("deepgram : réponse invalide")
	}
	return out.AccessToken, out.ExpiresIn, nil
}
