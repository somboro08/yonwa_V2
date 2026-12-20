package payments

import (
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

type Handlers struct {
	S       *Service
	Guard   *auth.Guard
	Limiter ratelimit.Limiter
	IP      *httpx.ClientIP
	// Idem est le middleware d'idempotence (Idempotency-Key) injecté par l'application.
	Idem httpx.Middleware
}

var rulePay = ratelimit.Rule{Name: "payments_user", Limit: 20, Window: time.Minute, FailClosed: true}
var ruleWebhook = ratelimit.Rule{Name: "payments_webhook_ip", Limit: 120, Window: time.Minute}

func (h *Handlers) Routes(r *httpx.Router) {
	authed := h.Guard.Authenticate(false)
	pay := httpx.RateLimit(h.Limiter, rulePay, httpx.ByUser(h.IP))

	r.GET("/payments/providers", h.providers)
	r.POST("/payments/initiate", h.initiate, authed, pay, h.Idem)
	r.POST("/payments/verify", h.verify, authed, pay)

	// Lien de paiement partagé : le jeton (UUID aléatoire) fait office de capacité ;
	// l'authentification est facultative.
	opt := h.Guard.Authenticate(true)
	ipLimit := httpx.RateLimit(h.Limiter, rulePay, httpx.ByIP(h.IP))
	r.GET("/payments/participant/{token}", h.linkInfo, ipLimit)
	r.POST("/payments/participant/{token}/initiate", h.linkInitiate, opt, ipLimit, h.Idem)
	r.POST("/payments/participant/{token}/verify", h.linkVerify, opt, ipLimit)

	r.POST("/payments/webhooks/{provider}", h.webhook, httpx.RateLimit(h.Limiter, ruleWebhook, httpx.ByIP(h.IP)))
}

func (h *Handlers) providers(w http.ResponseWriter, r *http.Request) error {
	type item struct {
		Name    string `json:"name"`
		Label   string `json:"label"`
		Default bool   `json:"default"`
		State   string `json:"state"`
	}
	var out []item
	for _, p := range h.S.Reg.List() {
		out = append(out, item{p.Name(), p.Label(), p.Name() == h.S.Reg.Default(), h.S.Reg.State(p.Name())})
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"providers": out})
}

func (h *Handlers) initiate(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	var in struct {
		BookingID string `json:"booking_id"`
		Provider  string `json:"provider"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.UUID("booking_id", in.BookingID)
	if err := v.Err(); err != nil {
		return err
	}
	out, err := h.S.Initiate(r.Context(), p, strings.ToLower(in.BookingID), strings.ToLower(in.Provider))
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusCreated, out)
}

func (h *Handlers) verify(w http.ResponseWriter, r *http.Request) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	var in struct {
		BookingID     string `json:"booking_id"`
		Provider      string `json:"provider"`
		TransactionID string `json:"transaction_id"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.UUID("booking_id", in.BookingID)
	v.Len("transaction_id", in.TransactionID, 3, 128)
	v.Required("provider", in.Provider)
	if err := v.Err(); err != nil {
		return err
	}
	out, err := h.S.Verify(r.Context(), p, strings.ToLower(in.BookingID), strings.ToLower(in.Provider), strings.TrimSpace(in.TransactionID))
	if err != nil {
		return err
	}
	status := http.StatusOK
	if out.Status == StatusPending {
		status = http.StatusAccepted
	}
	return httpx.JSON(w, status, out)
}

func tokenParam(r *http.Request) (string, error) { return httpx.PathUUID(r, "token") }

func (h *Handlers) linkInfo(w http.ResponseWriter, r *http.Request) error {
	t, err := tokenParam(r)
	if err != nil {
		return err
	}
	li, err := h.S.LinkInfo(r.Context(), t)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, li)
}

func (h *Handlers) linkInitiate(w http.ResponseWriter, r *http.Request) error {
	t, err := tokenParam(r)
	if err != nil {
		return err
	}
	var in struct {
		Provider string `json:"provider"`
		Name     string `json:"name"`
		Phone    string `json:"phone"`
		Email    string `json:"email"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	uid := ""
	if p := httpx.PrincipalFrom(r.Context()); p != nil {
		uid = p.UserID
	}
	out, err := h.S.InitiateParticipant(r.Context(), t, uid, Payer{Name: in.Name, Phone: in.Phone, Email: in.Email}, strings.ToLower(in.Provider))
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusCreated, out)
}

func (h *Handlers) linkVerify(w http.ResponseWriter, r *http.Request) error {
	t, err := tokenParam(r)
	if err != nil {
		return err
	}
	var in struct {
		Provider      string `json:"provider"`
		TransactionID string `json:"transaction_id"`
	}
	if err := httpx.DecodeJSON(r, &in); err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Len("transaction_id", in.TransactionID, 3, 128)
	v.Required("provider", in.Provider)
	if err := v.Err(); err != nil {
		return err
	}
	uid := ""
	if p := httpx.PrincipalFrom(r.Context()); p != nil {
		uid = p.UserID
	}
	out, err := h.S.VerifyParticipant(r.Context(), t, uid, strings.ToLower(in.Provider), strings.TrimSpace(in.TransactionID))
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, out)
}

func (h *Handlers) webhook(w http.ResponseWriter, r *http.Request) error {
	body, err := io.ReadAll(io.LimitReader(r.Body, 256<<10))
	if err != nil {
		return apperr.BadRequest("Corps illisible.")
	}
	if err := h.S.HandleWebhook(r.Context(), strings.ToLower(r.PathValue("provider")), r.Header, body); err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]bool{"received": true})
}
