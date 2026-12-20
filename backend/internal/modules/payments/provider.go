// Package payments : encaissement derrière une interface d'agrégateur.
//
// Pour brancher un nouvel agrégateur (FedaPay, CinetPay, Stripe...), il suffit
// d'implémenter Provider et de l'enregistrer dans le Registry : le service, les
// webhooks, le règlement en base et les endpoints ne changent pas. Plusieurs
// agrégateurs peuvent coexister ; le client choisit, ou le Registry bascule
// automatiquement sur le suivant si le premier est en panne.
package payments

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
)

type Status string

const (
	StatusSucceeded Status = "succeeded"
	StatusPending   Status = "pending"
	StatusFailed    Status = "failed"
)

// Mode indique comment le client termine le paiement.
type Mode string

const (
	ModeClientSDK Mode = "client_sdk" // widget/SDK du fournisseur côté app
	ModeRedirect  Mode = "redirect"   // le client ouvre RedirectURL
	ModeInstant   Mode = "instant"    // réglé immédiatement (simulation)
)

type Payer struct {
	Name  string
	Phone string
	Email string
}

type InitRequest struct {
	AttemptID   string
	BookingID   string
	AmountFCFA  int
	Currency    string
	Payer       Payer
	Description string
	ReturnURL   string
}

type InitResult struct {
	Mode        Mode
	ProviderRef string         // référence connue dès l'initialisation (peut être vide)
	RedirectURL string         // ModeRedirect
	ClientData  map[string]any // configuration à transmettre au SDK client (clé publique...)
	Settled     bool           // ModeInstant : déjà payé, ProviderRef renseignée
}

type Verification struct {
	Status      Status
	ProviderRef string
	AmountFCFA  int
	Raw         json.RawMessage
}

type WebhookEvent struct {
	EventID     string
	ProviderRef string
	Status      Status
	AmountFCFA  int
	Raw         json.RawMessage
}

type Provider interface {
	Name() string
	// Label : nom affiché dans l'application.
	Label() string
	Init(ctx context.Context, req InitRequest) (*InitResult, error)
	// Verify interroge le fournisseur : source de vérité du statut.
	Verify(ctx context.Context, providerRef string) (*Verification, error)
	// ParseWebhook authentifie (signature/secret) et décode une notification.
	ParseWebhook(h http.Header, body []byte) (*WebhookEvent, error)
}

var (
	ErrUnknownProvider = errors.New("fournisseur de paiement inconnu")
	ErrBadSignature    = errors.New("signature de webhook invalide")
)
