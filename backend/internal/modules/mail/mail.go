// Package mail : envoi d'e-mails derrière une interface (Resend aujourd'hui, SMTP/SES demain).
package mail

import (
	"context"
	"encoding/base64"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
)

type Attachment struct {
	Filename    string
	ContentType string
	Content     []byte
}

type Message struct {
	To             string
	Subject        string
	HTML           string
	Text           string
	Attachments    []Attachment
	IdempotencyKey string // évite les doublons en cas de rejeu
}

type Provider interface {
	Name() string
	Send(ctx context.Context, m Message) error
}

var ErrNotConfigured = errors.New("mail: aucun fournisseur configuré")

// Noop : fournisseur désactivé (développement) ; les envois échouent proprement.
type Noop struct{}

func (Noop) Name() string                        { return "noop" }
func (Noop) Send(context.Context, Message) error { return ErrNotConfigured }

// Resend implémente Provider via l'API HTTP de Resend.
type Resend struct {
	APIKey   string
	From     string
	FromName string
	BaseURL  string
	hc       *httpc.Client
}

func NewResend(apiKey, from, fromName string) *Resend {
	return &Resend{APIKey: apiKey, From: from, FromName: fromName, BaseURL: "https://api.resend.com",
		hc: httpc.New("resend", 20*time.Second)}
}

func (r *Resend) Name() string { return "resend" }

func (r *Resend) Send(ctx context.Context, m Message) error {
	if r.APIKey == "" || r.From == "" {
		return ErrNotConfigured
	}
	if m.To == "" || strings.ContainsAny(m.To, "\r\n") || strings.ContainsAny(m.Subject, "\r\n") {
		return errors.New("mail: destinataire ou objet invalide")
	}
	from := r.From
	if r.FromName != "" {
		from = fmt.Sprintf("%s <%s>", strings.NewReplacer(`"`, "", "<", "", ">", "").Replace(r.FromName), r.From)
	}
	payload := map[string]any{"from": from, "to": []string{m.To}, "subject": m.Subject}
	if m.HTML != "" {
		payload["html"] = m.HTML
	}
	if m.Text != "" {
		payload["text"] = m.Text
	}
	if len(m.Attachments) > 0 {
		var at []map[string]string
		for _, a := range m.Attachments {
			at = append(at, map[string]string{"filename": a.Filename, "content": base64.StdEncoding.EncodeToString(a.Content)})
		}
		payload["attachments"] = at
	}
	h := map[string]string{"Authorization": "Bearer " + r.APIKey}
	if m.IdempotencyKey != "" {
		h["Idempotency-Key"] = m.IdempotencyKey // permet de rejouer sans doublon
	}
	res, err := r.hc.PostJSON(ctx, r.BaseURL+"/emails", h, payload, m.IdempotencyKey != "")
	if err != nil {
		return fmt.Errorf("mail: resend: %w", err)
	}
	if res.Status != http.StatusOK && res.Status != http.StatusCreated {
		return fmt.Errorf("mail: resend a répondu %d", res.Status)
	}
	return nil
}
