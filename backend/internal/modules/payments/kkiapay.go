package payments

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpc"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
)

// Kkiapay : le paiement se fait dans le SDK de l'application (clé publique) ;
// le backend confirme ensuite la transaction avec la clé privée.
type Kkiapay struct {
	PublicKey  string
	PrivateKey string
	Secret     string
	Sandbox    bool
	WebhookKey string
	BaseURL    string
	hc         *httpc.Client
}

func NewKkiapay(pub, priv, secret, webhook string, sandbox bool) *Kkiapay {
	return &Kkiapay{PublicKey: pub, PrivateKey: priv, Secret: secret, WebhookKey: webhook, Sandbox: sandbox,
		BaseURL: "https://api.kkiapay.me", hc: httpc.New("kkiapay", 20*time.Second)}
}

func (k *Kkiapay) Name() string  { return "kkiapay" }
func (k *Kkiapay) Label() string { return "Mobile Money (KKiaPay)" }

func (k *Kkiapay) Init(_ context.Context, req InitRequest) (*InitResult, error) {
	if k.PublicKey == "" || k.PrivateKey == "" {
		return nil, resilience.Permanent{Err: fmt.Errorf("KKiaPay non configuré")}
	}
	return &InitResult{Mode: ModeClientSDK, ClientData: map[string]any{
		"public_key": k.PublicKey, "sandbox": k.Sandbox, "amount": req.AmountFCFA,
		"reference": req.AttemptID, "name": req.Payer.Name, "phone": req.Payer.Phone, "email": req.Payer.Email,
	}}, nil
}

func (k *Kkiapay) Verify(ctx context.Context, ref string) (*Verification, error) {
	if k.PrivateKey == "" {
		return nil, resilience.Permanent{Err: fmt.Errorf("KKiaPay non configuré")}
	}
	h := map[string]string{"x-private-key": k.PrivateKey}
	if k.PublicKey != "" {
		h["x-api-key"] = k.PublicKey
	}
	if k.Secret != "" {
		h["x-secret-key"] = k.Secret
	}
	resp, err := k.hc.PostJSON(ctx, k.BaseURL+"/api/v1/transactions/status", h, map[string]string{"transactionId": ref}, true)
	if err != nil {
		return nil, err
	}
	if resp.Status == http.StatusNotFound || resp.Status == http.StatusBadRequest {
		return &Verification{Status: StatusFailed, ProviderRef: ref, Raw: resp.Body}, nil
	}
	if !resp.OK() {
		return nil, fmt.Errorf("kkiapay : statut %d", resp.Status)
	}
	var out struct {
		Status        string      `json:"status"`
		TransactionID string      `json:"transactionId"`
		Amount        json.Number `json:"amount"`
	}
	if err := resp.JSON(&out); err != nil {
		return nil, fmt.Errorf("kkiapay : réponse invalide : %w", err)
	}
	if out.TransactionID != "" && out.TransactionID != ref {
		return nil, resilience.Permanent{Err: fmt.Errorf("kkiapay : référence incohérente")}
	}
	amount, _ := out.Amount.Float64()
	v := &Verification{ProviderRef: ref, AmountFCFA: int(amount), Raw: resp.Body}
	switch strings.ToUpper(out.Status) {
	case "SUCCESS":
		v.Status = StatusSucceeded
	case "PENDING":
		v.Status = StatusPending
	default:
		v.Status = StatusFailed
	}
	return v, nil
}

// ParseWebhook : KKiaPay signe avec le secret configuré dans le tableau de bord ;
// l'en-tête x-kkiapay-secret contient ce secret (comparaison à temps constant),
// et une signature HMAC-SHA256 (x-kkiapay-signature) est acceptée si présente.
func (k *Kkiapay) ParseWebhook(h http.Header, body []byte) (*WebhookEvent, error) {
	if k.WebhookKey == "" {
		return nil, ErrBadSignature
	}
	ok := false
	if got := h.Get("X-Kkiapay-Secret"); got != "" && hmac.Equal([]byte(got), []byte(k.WebhookKey)) {
		ok = true
	}
	if sig := h.Get("X-Kkiapay-Signature"); sig != "" {
		m := hmac.New(sha256.New, []byte(k.WebhookKey))
		m.Write(body)
		if hmac.Equal([]byte(sig), []byte(hex.EncodeToString(m.Sum(nil)))) {
			ok = true
		}
	}
	if !ok {
		return nil, ErrBadSignature
	}
	var in struct {
		TransactionID string      `json:"transactionId"`
		Event         string      `json:"event"`
		IsPaymentSucc bool        `json:"isPaymentSucces"`
		Amount        json.Number `json:"amount"`
	}
	if err := json.Unmarshal(body, &in); err != nil || in.TransactionID == "" {
		return nil, fmt.Errorf("webhook kkiapay illisible")
	}
	amount, _ := in.Amount.Float64()
	st := StatusFailed
	if in.IsPaymentSucc || strings.Contains(strings.ToUpper(in.Event), "SUCCESS") {
		st = StatusSucceeded
	}
	// l'identifiant d'événement combine transaction et statut : rejouer la même notification est inoffensif
	return &WebhookEvent{EventID: in.TransactionID + ":" + string(st), ProviderRef: in.TransactionID,
		Status: st, AmountFCFA: int(amount), Raw: body}, nil
}
