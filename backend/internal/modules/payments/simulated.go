package payments

import (
	"context"
	"net/http"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

// Simulated règle instantanément sans argent réel : pour la période où aucun
// agrégateur n'est actif. Les réservations sont marquées payment_status='simulated'
// et n'alimentent jamais le solde des artisans.
type Simulated struct{}

func (Simulated) Name() string  { return "simulated" }
func (Simulated) Label() string { return "Paiement simulé (démo)" }

func (Simulated) Init(_ context.Context, req InitRequest) (*InitResult, error) {
	return &InitResult{Mode: ModeInstant, Settled: true, ProviderRef: "SIM-" + req.AttemptID}, nil
}

func (Simulated) Verify(_ context.Context, ref string) (*Verification, error) {
	return nil, resilience.Permanent{Err: ErrUnknownProvider}
}

func (Simulated) ParseWebhook(http.Header, []byte) (*WebhookEvent, error) {
	return nil, ErrBadSignature
}
