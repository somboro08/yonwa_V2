package payments

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/audit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/resilience"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
)

// PaidHook est appelé (en arrière-plan) quand une réservation vient d'être réglée :
// envoi du ticket par e-mail, notification...
type PaidHook func(ctx context.Context, bookingID string)

type Service struct {
	DB     *db.DB
	Reg    *Registry
	Keys   *seal.Keyring
	Audit  *audit.Logger
	Log    *slog.Logger
	OnPaid PaidHook
}

type booking struct {
	ID            string
	UserID        string
	Status        string
	PaymentMethod string
	PaymentStatus string
	Total         int
	FullName      string
	Phone         string
	Date          time.Time
	Participants  int
}

func (s *Service) loadBooking(ctx context.Context, id string) (*booking, error) {
	var b booking
	var method, pstatus *string
	err := s.DB.Service().QueryRow(ctx, `select id::text, user_id::text, status, payment_method, payment_status, total_fcfa,
		full_name, phone, date, participants from public.bookings where id = $1::uuid`, id).
		Scan(&b.ID, &b.UserID, &b.Status, &method, &pstatus, &b.Total, &b.FullName, &b.Phone, &b.Date, &b.Participants)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, apperr.NotFound("Réservation introuvable.")
	}
	if err != nil {
		return nil, err
	}
	if method != nil {
		b.PaymentMethod = strings.ToLower(*method)
	}
	if pstatus != nil {
		b.PaymentStatus = *pstatus
	}
	return &b, nil
}

func isCash(m string) bool {
	return m == "cash" || m == "espèces" || m == "especes" || m == "cash_on_site"
}

// InitiateResponse est ce que le client reçoit pour finaliser le paiement.
type InitiateResponse struct {
	Provider    string         `json:"provider"`
	Mode        Mode           `json:"mode"`
	AttemptID   string         `json:"attempt_id"`
	AmountFCFA  int            `json:"amount_fcfa"`
	RedirectURL string         `json:"redirect_url,omitempty"`
	ClientData  map[string]any `json:"client_data,omitempty"`
	Settled     bool           `json:"settled"`
	BookingID   string         `json:"booking_id"`
}

// Initiate démarre le paiement d'une réservation en attente.
func (s *Service) Initiate(ctx context.Context, p *httpx.Principal, bookingID, providerName string) (*InitiateResponse, error) {
	b, err := s.loadBooking(ctx, bookingID)
	if err != nil {
		return nil, err
	}
	if b.UserID != p.UserID {
		return nil, apperr.NotFound("Réservation introuvable.")
	}
	if err := s.checkPayable(b); err != nil {
		return nil, err
	}
	return s.initiate(ctx, b.ID, "", p.UserID, b.Total, Payer{Name: b.FullName, Phone: b.Phone, Email: p.Email},
		"Réservation Yonwa", providerName, func(ref string, simulated bool) error {
			_, err := s.settleBooking(ctx, b.ID, p.UserID, ref, b.Total, simulated)
			return err
		})
}

func (s *Service) checkPayable(b *booking) error {
	switch {
	case b.Status == "paid":
		return apperr.Conflict("Cette réservation est déjà réglée.")
	case strings.ToLower(b.Status) != "pending":
		return apperr.Conflict("Cette réservation ne peut plus être réglée.")
	case isCash(b.PaymentMethod):
		return apperr.Conflict("Cette réservation se règle en espèces sur place.")
	case b.Total <= 0:
		return apperr.Conflict("Montant invalide.")
	}
	return nil
}

func (s *Service) initiate(ctx context.Context, bookingID, linkID, userID string, amount int, payer Payer, desc, providerName string,
	settle func(ref string, simulated bool) error) (*InitiateResponse, error) {
	if providerName != "" {
		if _, err := s.Reg.Get(providerName); err != nil {
			return nil, apperr.BadRequest("Fournisseur de paiement non disponible.")
		}
	}
	var attemptID string
	if err := s.DB.Service().QueryRow(ctx, `insert into public.api_payment_attempts
		(booking_id, payment_link_id, user_id, provider, amount_fcfa, status)
		values ($1::uuid, nullif($2,'')::uuid, nullif($3,'')::uuid, $4, $5, 'initiated') returning id::text`,
		bookingID, linkID, userID, coalesceStr(providerName, s.Reg.Default()), amount).Scan(&attemptID); err != nil {
		return nil, err
	}
	prov, res, err := s.Reg.Init(ctx, providerName, InitRequest{AttemptID: attemptID, BookingID: bookingID,
		AmountFCFA: amount, Currency: "XOF", Payer: payer, Description: desc})
	if err != nil {
		_, _ = s.DB.Service().Exec(ctx, "update public.api_payment_attempts set status='failed', updated_at=now() where id=$1::uuid", attemptID)
		if resilience.IsPermanent(err) || errors.Is(err, resilience.ErrOpen) {
			return nil, apperr.Unavailable("Le paiement en ligne est momentanément indisponible.").Wrap(err)
		}
		return nil, apperr.BadGateway("Le service de paiement n'a pas répondu.").Wrap(err)
	}
	_, _ = s.DB.Service().Exec(ctx, `update public.api_payment_attempts
		set provider=$2, provider_ref=nullif($3,''), status=$4, updated_at=now() where id=$1::uuid`,
		attemptID, prov.Name(), res.ProviderRef, map[bool]string{true: "pending", false: "initiated"}[res.Settled])
	out := &InitiateResponse{Provider: prov.Name(), Mode: res.Mode, AttemptID: attemptID, AmountFCFA: amount,
		RedirectURL: res.RedirectURL, ClientData: res.ClientData, BookingID: bookingID}
	if out.ClientData != nil {
		out.ClientData["data"] = attemptID // renvoyé par l'agrégateur (stateData) pour rattacher les webhooks
	}
	if res.Settled {
		if err := settle(res.ProviderRef, prov.Name() == "simulated"); err != nil {
			_, _ = s.DB.Service().Exec(ctx, "update public.api_payment_attempts set status='failed', updated_at=now() where id=$1::uuid", attemptID)
			return nil, err
		}
		_, _ = s.DB.Service().Exec(ctx, "update public.api_payment_attempts set status='succeeded', updated_at=now() where id=$1::uuid", attemptID)
		out.Settled = true
	}
	return out, nil
}

func coalesceStr(a, b string) string {
	if a != "" {
		return a
	}
	return b
}

// VerifyResult décrit l'issue d'une vérification.
type VerifyResult struct {
	Status      Status `json:"status"`
	BookingID   string `json:"booking_id,omitempty"`
	Participant int    `json:"participant_index,omitempty"`
	AmountFCFA  int    `json:"amount_fcfa,omitempty"`
	AlreadyPaid bool   `json:"already_paid,omitempty"`
}

// Verify confirme auprès du fournisseur puis règle la réservation.
func (s *Service) Verify(ctx context.Context, p *httpx.Principal, bookingID, providerName, ref string) (*VerifyResult, error) {
	b, err := s.loadBooking(ctx, bookingID)
	if err != nil {
		return nil, err
	}
	if b.UserID != p.UserID {
		return nil, apperr.NotFound("Réservation introuvable.")
	}
	prov, err := s.Reg.Get(providerName)
	if err != nil {
		return nil, apperr.BadRequest("Fournisseur de paiement inconnu.")
	}
	v, err := s.verifyWithProvider(ctx, prov, ref)
	if err != nil {
		return nil, err
	}
	switch v.Status {
	case StatusPending:
		return &VerifyResult{Status: StatusPending, BookingID: bookingID}, nil
	case StatusFailed:
		s.markAttempt(ctx, prov.Name(), ref, bookingID, "failed", v)
		return nil, apperr.New(http.StatusPaymentRequired, "payment_not_confirmed", "Le paiement n'a pas été confirmé.")
	}
	res, err := s.settleBooking(ctx, bookingID, p.UserID, ref, v.AmountFCFA, false)
	if err != nil {
		return nil, err
	}
	s.markAttempt(ctx, prov.Name(), ref, bookingID, "succeeded", v)
	s.Audit.RecordAs(ctx, p.UserID, "", httpx.RequestID(ctx), "payment.settled", "booking", bookingID, map[string]any{"provider": prov.Name(), "amount": v.AmountFCFA})
	return &VerifyResult{Status: StatusSucceeded, BookingID: bookingID, AmountFCFA: v.AmountFCFA, AlreadyPaid: res.Replayed}, nil
}

func (s *Service) verifyWithProvider(ctx context.Context, prov Provider, ref string) (*Verification, error) {
	var v *Verification
	err := s.Reg.breakers[prov.Name()].Do(ctx, func(ctx context.Context) error {
		var e error
		v, e = prov.Verify(ctx, ref)
		return e
	})
	if err != nil {
		if resilience.IsPermanent(err) {
			return nil, apperr.BadRequest("Référence de paiement invalide.").Wrap(err)
		}
		return nil, apperr.BadGateway("Impossible de confirmer le paiement pour le moment. Réessaie.").Wrap(err)
	}
	return v, nil
}

func (s *Service) markAttempt(ctx context.Context, provider, ref, bookingID, status string, v *Verification) {
	payload := ""
	if v != nil && len(v.Raw) > 0 && s.Keys != nil {
		payload, _ = s.Keys.Encrypt(string(v.Raw), "api_payment_attempts:"+provider+":"+ref)
	}
	_, err := s.DB.Service().Exec(ctx, `insert into public.api_payment_attempts
		(booking_id, provider, provider_ref, amount_fcfa, status, payload_enc)
		values ($1::uuid, $2, $3, $4, $5, nullif($6,''))
		on conflict (provider, provider_ref) where provider_ref is not null
		do update set status = excluded.status, payload_enc = coalesce(excluded.payload_enc, public.api_payment_attempts.payload_enc), updated_at = now()`,
		bookingID, provider, ref, amountOf(v), status, payload)
	if err != nil {
		s.Log.Warn("journal de tentative de paiement non enregistré", "err", err)
	}
}

func amountOf(v *Verification) int {
	if v == nil {
		return 0
	}
	return v.AmountFCFA
}

type settleOutcome struct {
	BookingID   string `json:"booking_id"`
	Replayed    bool   `json:"replayed"`
	Participant int    `json:"participant_index"`
	Amount      int    `json:"amount"`
}

func (s *Service) settleBooking(ctx context.Context, bookingID, userID, ref string, amount int, simulated bool) (*settleOutcome, error) {
	var raw []byte
	err := s.DB.Service().QueryRow(ctx, "select public.api_settle_booking_payment($1::uuid, nullif($2,'')::uuid, $3, $4, $5)",
		bookingID, userID, ref, amount, simulated).Scan(&raw)
	if err != nil {
		return nil, err
	}
	var out settleOutcome
	_ = json.Unmarshal(raw, &out)
	if !out.Replayed && s.OnPaid != nil {
		go func() {
			c, cancel := context.WithTimeout(context.Background(), 90*time.Second)
			defer cancel()
			s.OnPaid(c, bookingID)
		}()
	}
	return &out, nil
}

// ---------------------------------------------------------------------------
// Paiement d'une place par un participant (lien de paiement)

type LinkInfo struct {
	BookingID   string `json:"booking_id"`
	Participant int    `json:"participant_index"`
	AmountFCFA  int    `json:"amount_fcfa"`
	Status      string `json:"status"`
	Experience  string `json:"experience_title"`
	Date        string `json:"date"`
	linkID      string
}

func (s *Service) LinkInfo(ctx context.Context, token string) (*LinkInfo, error) {
	var li LinkInfo
	var title *string
	var date time.Time
	err := s.DB.Service().QueryRow(ctx, `select l.id::text, l.booking_id::text, l.participant_index, l.amount_fcfa, l.status, b.experience_title, b.date
		from public.booking_payment_links l join public.bookings b on b.id = l.booking_id
		where l.token = $1::uuid`, token).Scan(&li.linkID, &li.BookingID, &li.Participant, &li.AmountFCFA, &li.Status, &title, &date)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, apperr.NotFound("Lien de paiement invalide.")
	}
	if err != nil {
		return nil, err
	}
	if title != nil {
		li.Experience = *title
	}
	li.Date = date.UTC().Format(time.RFC3339)
	return &li, nil
}

func (s *Service) InitiateParticipant(ctx context.Context, token, userID string, payer Payer, providerName string) (*InitiateResponse, error) {
	li, err := s.LinkInfo(ctx, token)
	if err != nil {
		return nil, err
	}
	if li.Status != "pending" {
		return nil, apperr.Conflict("Cette place est déjà réglée.")
	}
	return s.initiate(ctx, li.BookingID, li.linkID, userID, li.AmountFCFA, payer, "Place Yonwa", providerName,
		func(ref string, _ bool) error {
			_, err := s.settleParticipant(ctx, token, userID, ref, li.AmountFCFA)
			return err
		})
}

func (s *Service) VerifyParticipant(ctx context.Context, token, userID, providerName, ref string) (*VerifyResult, error) {
	li, err := s.LinkInfo(ctx, token)
	if err != nil {
		return nil, err
	}
	prov, err := s.Reg.Get(providerName)
	if err != nil {
		return nil, apperr.BadRequest("Fournisseur de paiement inconnu.")
	}
	v, err := s.verifyWithProvider(ctx, prov, ref)
	if err != nil {
		return nil, err
	}
	if v.Status == StatusPending {
		return &VerifyResult{Status: StatusPending, BookingID: li.BookingID}, nil
	}
	if v.Status != StatusSucceeded {
		return nil, apperr.New(http.StatusPaymentRequired, "payment_not_confirmed", "Le paiement n'a pas été confirmé.")
	}
	out, err := s.settleParticipant(ctx, token, userID, ref, v.AmountFCFA)
	if err != nil {
		return nil, err
	}
	s.markAttempt(ctx, prov.Name(), ref, li.BookingID, "succeeded", v)
	return &VerifyResult{Status: StatusSucceeded, BookingID: out.BookingID, Participant: out.Participant, AmountFCFA: out.Amount, AlreadyPaid: out.Replayed}, nil
}

func (s *Service) settleParticipant(ctx context.Context, token, userID, ref string, amount int) (*settleOutcome, error) {
	var raw []byte
	err := s.DB.Service().QueryRow(ctx, "select public.api_settle_participant_payment($1::uuid, nullif($2,'')::uuid, $3, $4)",
		token, userID, ref, amount).Scan(&raw)
	if err != nil {
		return nil, err
	}
	var out settleOutcome
	_ = json.Unmarshal(raw, &out)
	return &out, nil
}

// ---------------------------------------------------------------------------
// Webhooks

// HandleWebhook authentifie la notification, la dédoublonne, puis re-vérifie
// auprès du fournisseur avant de régler : le corps du webhook n'est jamais
// une preuve de paiement à lui seul.
func (s *Service) HandleWebhook(ctx context.Context, providerName string, h http.Header, body []byte) error {
	prov, err := s.Reg.Get(providerName)
	if err != nil {
		return apperr.NotFound("Fournisseur inconnu.")
	}
	ev, err := prov.ParseWebhook(h, body)
	if err != nil {
		if errors.Is(err, ErrBadSignature) {
			return apperr.Unauthorized("Signature invalide.")
		}
		return apperr.BadRequest("Notification illisible.")
	}
	tag, err := s.DB.Service().Exec(ctx, `insert into public.api_webhook_events(provider, event_id) values ($1, $2) on conflict do nothing`, prov.Name(), ev.EventID)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return nil // déjà traité
	}
	outcome := "ignored"
	defer func() {
		_, _ = s.DB.Service().Exec(context.WithoutCancel(ctx),
			"update public.api_webhook_events set processed_at=now(), outcome=$3 where provider=$1 and event_id=$2", prov.Name(), ev.EventID, outcome)
	}()
	if ev.Status != StatusSucceeded {
		outcome = "not_success"
		return nil
	}
	// rattacher la notification à une réservation via la tentative (stateData = id de tentative)
	var st struct {
		StateData string `json:"stateData"`
	}
	_ = json.Unmarshal(body, &st)
	if !httpx.IsUUID(st.StateData) {
		outcome = "unmatched"
		s.Log.Warn("webhook de paiement sans rattachement", "provider", prov.Name(), "ref", ev.ProviderRef)
		return nil
	}
	var bookingID, linkID string
	err = s.DB.Service().QueryRow(ctx, "select booking_id::text, coalesce(payment_link_id::text,'') from public.api_payment_attempts where id=$1::uuid and provider=$2",
		st.StateData, prov.Name()).Scan(&bookingID, &linkID)
	if err != nil {
		outcome = "unmatched"
		return nil
	}
	v, err := s.verifyWithProvider(ctx, prov, ev.ProviderRef)
	if err != nil {
		outcome = "verify_failed"
		return err // 5xx : le fournisseur rejouera la notification
	}
	if v.Status != StatusSucceeded {
		outcome = "not_confirmed"
		return nil
	}
	if linkID != "" {
		var token string
		if err := s.DB.Service().QueryRow(ctx, "select token::text from public.booking_payment_links where id=$1::uuid", linkID).Scan(&token); err == nil {
			_, err = s.settleParticipant(ctx, token, "", ev.ProviderRef, v.AmountFCFA)
		}
		if err != nil {
			outcome = "settle_error"
			return nil
		}
	} else if _, err = s.settleBooking(ctx, bookingID, "", ev.ProviderRef, v.AmountFCFA, false); err != nil {
		outcome = "settle_error"
		s.Log.Error("règlement par webhook impossible", "booking", bookingID, "err", err)
		return nil // erreur métier (déjà payé, créneau perdu...) : inutile de rejouer
	}
	s.markAttempt(ctx, prov.Name(), ev.ProviderRef, bookingID, "succeeded", v)
	outcome = "settled"
	return nil
}
