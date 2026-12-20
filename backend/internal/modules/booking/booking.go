// Package booking : devis, achat de tickets, réservations, tickets (PDF, e-mail) et contrôle à l'entrée.
package booking

import (
	"context"
	"fmt"
	"html"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/mail"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/payments"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

type Handlers struct {
	*kit.Deps
	Pay  *payments.Service
	Mail mail.Provider
}

var (
	ruleCheckout = ratelimit.Rule{Name: "checkout", Limit: 15, Window: time.Minute, FailClosed: true}
	ruleQuote    = ratelimit.Rule{Name: "quote", Limit: 60, Window: time.Minute}
	ruleValidate = ratelimit.Rule{Name: "ticket_validate", Limit: 120, Window: time.Minute}
	ruleMail     = ratelimit.Rule{Name: "ticket_mail", Limit: 5, Window: 10 * time.Minute, FailClosed: true}
)

func (h *Handlers) Routes(r *httpx.Router) {
	a := h.Authed()
	r.POST("/checkout/quote", h.quote, a, h.Limit(ruleQuote))
	r.POST("/checkout/tickets", h.checkout, a, h.Limit(ruleCheckout), h.Idem)

	r.GET("/bookings", h.myBookings, a)
	r.GET("/bookings/{id}", h.booking, a)
	r.POST("/bookings/{id}/cancel", h.cancel, a, h.Limit(ruleCheckout))
	r.GET("/bookings/{id}/payment-links", h.paymentLinks, a)
	r.GET("/artisan/bookings", h.artisanBookings, a, auth.RequireArtisan())

	r.GET("/tickets", h.myTickets, a)
	r.GET("/bookings/{id}/tickets", h.bookingTickets, a)
	r.GET("/bookings/{id}/tickets.pdf", h.pdf, a, h.Limit(ruleQuote))
	r.POST("/bookings/{id}/tickets/email", h.resendEmail, a, h.Limit(ruleMail))
	r.POST("/tickets/validate", h.validate, a, h.Limit(ruleValidate))
}

type checkoutIn struct {
	ExperienceID string `json:"experience_id"`
	Quantity     int    `json:"quantity"`
	Date         string `json:"date"` // AAAA-MM-JJ
	TimeSlotID   string `json:"time_slot_id"`
	FullName     string `json:"full_name"`
	Phone        string `json:"phone"`
	Mode         string `json:"mode"` // simulated | pending | cash
	Provider     string `json:"provider"`
	CouponCode   string `json:"coupon_code"`
	RequestID    string `json:"request_id"`
}

func (in *checkoutIn) validate(quote bool) error {
	v := httpx.NewValidator()
	v.UUID("experience_id", in.ExperienceID)
	v.Check(in.Quantity >= 1 && in.Quantity <= 20, "quantity", "Entre 1 et 20 tickets.")
	v.Len("coupon_code", in.CouponCode, 0, 40)
	if !quote {
		v.Check(len(in.Date) == 10, "date", "Date invalide (AAAA-MM-JJ).")
		if in.TimeSlotID != "" {
			v.UUID("time_slot_id", in.TimeSlotID)
		}
		v.Len("full_name", strings.TrimSpace(in.FullName), 2, 100)
		v.Len("phone", strings.TrimSpace(in.Phone), 8, 30)
		v.Check(in.Mode == "simulated" || in.Mode == "pending" || in.Mode == "cash", "mode", "simulated, pending ou cash.")
		if in.RequestID != "" {
			v.UUID("request_id", in.RequestID)
		}
	}
	return v.Err()
}

func (h *Handlers) quote(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[checkoutIn](r)
	if err != nil {
		return err
	}
	if err := in.validate(true); err != nil {
		return err
	}
	out, err := db.Row(r.Context(), h.DB.Service(), `select public.book_ticket_v2($1::uuid,$2::uuid,$3,null,null,null,null,'pending','quote',$4,null,true) as quote`,
		p.UserID, in.ExperienceID, in.Quantity, in.CouponCode)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, out)
}

func (h *Handlers) checkout(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[checkoutIn](r)
	if err != nil {
		return err
	}
	if err := in.validate(false); err != nil {
		return err
	}
	if in.Mode == "simulated" {
		if _, err := h.Pay.Reg.Get("simulated"); err != nil {
			return apperr.Forbidden("Le paiement simulé n'est pas activé.")
		}
	}
	if in.Mode == "pending" {
		if _, err := h.Pay.Reg.Get(strings.ToLower(in.Provider)); err != nil {
			return apperr.BadRequest("Fournisseur de paiement indisponible.")
		}
	}
	reqID := in.RequestID
	if reqID == "" {
		reqID = uuid.NewString() // sans request_id, pas de rejeu possible mais l'achat reste valide
	}
	provider := strings.ToLower(strings.TrimSpace(in.Provider))
	var slot any
	if in.TimeSlotID != "" {
		slot = in.TimeSlotID
	}
	var res struct {
		BookingID string `json:"booking_id"`
		Amount    int    `json:"amount"`
		Replayed  bool   `json:"replayed"`
		Status    string `json:"status"`
	}
	err = h.DB.Tx(r.Context(), func(tx db.Q) error {
		raw, e := db.Row(r.Context(), tx, `select public.book_ticket_v2($1::uuid,$2::uuid,$3,$4::date,$5::uuid,$6,$7,$8,$9,$10,$11::uuid,false) as res`,
			p.UserID, in.ExperienceID, in.Quantity, in.Date, slot, strings.TrimSpace(in.FullName), strings.TrimSpace(in.Phone),
			in.Mode, nilStr(provider), nilStr(in.CouponCode), reqID)
		if e != nil {
			return e
		}
		return decodeInner(raw, "res", &res)
	})
	if err != nil {
		return err
	}
	h.Audit.Record(r, "checkout."+in.Mode, "booking", res.BookingID, map[string]any{"amount": res.Amount, "replayed": res.Replayed})

	out := map[string]any{"booking_id": res.BookingID, "amount": res.Amount, "status": res.Status, "replayed": res.Replayed, "mode": in.Mode}
	switch in.Mode {
	case "simulated":
		if !res.Replayed {
			h.afterPaid(res.BookingID)
		}
	case "pending":
		init, err := h.Pay.Initiate(r.Context(), p, res.BookingID, provider)
		if err != nil {
			// la réservation reste « pending » : le client peut relancer /payments/initiate
			out["payment_error"] = apperr.From(err).Message
		} else {
			out["payment"] = init
		}
	case "cash":
		h.notifyArtisanCash(r.Context(), res.BookingID)
	}
	status := http.StatusCreated
	if res.Replayed {
		status = http.StatusOK
	}
	return httpx.JSON(w, status, out)
}

func nilStr(s string) any {
	if s == "" {
		return nil
	}
	return s
}

// afterPaid : e-mail du billet + notification, sans jamais faire échouer l'achat.
func (h *Handlers) afterPaid(bookingID string) {
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 45*time.Second)
		defer cancel()
		h.OnPaid(ctx, bookingID)
	}()
}

// OnPaid est aussi branché comme hook de payments.Service.
func (h *Handlers) OnPaid(ctx context.Context, bookingID string) {
	var userID, title string
	if err := h.DB.Service().QueryRow(ctx, "select user_id::text, experience_title from public.bookings where id=$1::uuid", bookingID).Scan(&userID, &title); err != nil {
		h.Log.Warn("OnPaid: réservation introuvable", "booking", bookingID, "err", err)
		return
	}
	h.Notify(ctx, userID, "booking_paid", "Réservation confirmée", "Ton billet pour « "+title+" » est prêt.", map[string]any{"booking_id": bookingID})
	if err := h.sendTicketsEmail(ctx, bookingID); err != nil {
		h.Log.Warn("e-mail du billet non envoyé", "booking", bookingID, "err", err)
	}
}

func (h *Handlers) notifyArtisanCash(ctx context.Context, bookingID string) {
	var guide, title string
	err := h.DB.Service().QueryRow(ctx, `select e.guide_id::text, b.experience_title from public.bookings b
		join public.experiences e on e.id = b.experience_id where b.id=$1::uuid`, bookingID).Scan(&guide, &title)
	if err == nil {
		h.Notify(ctx, guide, "booking_cash", "Nouvelle réservation (espèces)", "Une réservation à régler sur place pour « "+title+" ».", map[string]any{"booking_id": bookingID})
	}
}

func (h *Handlers) myBookings(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	limit, offset := httpx.Page(r, 30, 100)
	rows, err := h.UserRows(r, "select * from public.bookings where user_id=$1::uuid order by created_at desc limit $2 offset $3", p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) booking(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	row, err := h.UserRow(r, `select b.*, (select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at), '[]'::jsonb) from public.tickets t where t.booking_id = b.id) as tickets
		from public.bookings b where b.id=$1::uuid and b.user_id=$2::uuid`, id, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) cancel(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	// Seule une réservation non réglée peut être annulée ici (les remboursements passent par l'admin).
	var n int64
	err = h.DB.ServiceTx(r.Context(), func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), `update public.bookings set status='annulée'
			where id=$1::uuid and user_id=$2::uuid and status='pending'`, id, p.UserID)
		n = tag.RowsAffected()
		return e
	})
	if err != nil {
		return err
	}
	if n == 0 {
		return apperr.Conflict("Cette réservation ne peut pas être annulée (déjà réglée ou introuvable).")
	}
	h.Audit.Record(r, "booking.cancel", "booking", id, nil)
	return httpx.NoContent(w)
}

func (h *Handlers) paymentLinks(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select l.id, l.participant_index, l.token, l.amount_fcfa, l.status, l.paid_at
		from public.booking_payment_links l join public.bookings b on b.id = l.booking_id
		where l.booking_id=$1::uuid and b.user_id=$2::uuid order by l.participant_index`, id, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) artisanBookings(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select b.* from public.bookings b
		join public.experiences e on e.id = b.experience_id
		where e.guide_id = $1::uuid order by b.created_at desc limit $2 offset $3`, p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) myTickets(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := h.UserRows(r, `select t.*, b.experience_title, b.date as booking_date, b.full_name from public.tickets t
		join public.bookings b on b.id = t.booking_id
		where t.purchaser_user_id=$1::uuid order by t.created_at desc limit $2 offset $3`, p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) bookingTickets(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select t.* from public.tickets t
		join public.bookings b on b.id = t.booking_id
		where t.booking_id=$1::uuid and b.user_id=$2::uuid order by t.created_at`, id, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

// loadTicketData rassemble ce qu'il faut pour le PDF et l'e-mail (propriétaire contrôlé si userID != "").
func (h *Handlers) loadTicketData(ctx context.Context, bookingID, userID string) ([]ticketData, string, error) {
	rows, err := h.DB.Service().Query(ctx, `select t.ticket_code, t.qr_token, coalesce(t.ticket_type,'Standard'),
		b.experience_title, coalesce(e.city,''), b.date, b.full_name, b.participants,
		coalesce(to_char(s.start_time,'HH24:MI') || ' - ' || to_char(s.end_time,'HH24:MI'), ''), coalesce(p.email,'')
		from public.tickets t
		join public.bookings b on b.id = t.booking_id
		join public.experiences e on e.id = b.experience_id
		left join public.time_slots s on s.id = b.time_slot_id
		left join public.profiles p on p.id = b.user_id
		where t.booking_id=$1::uuid and ($2 = '' or b.user_id = nullif($2,'')::uuid) and t.status in ('VALID','USED')
		order by t.created_at`, bookingID, userID)
	if err != nil {
		return nil, "", err
	}
	defer rows.Close()
	var out []ticketData
	email := ""
	for rows.Next() {
		var t ticketData
		var date time.Time
		if err := rows.Scan(&t.Code, &t.QRToken, &t.Type, &t.Title, &t.City, &date, &t.Holder, &t.Quantity, &t.Slot, &email); err != nil {
			return nil, "", err
		}
		loc, e := time.LoadLocation("Africa/Porto-Novo")
		if e != nil {
			loc = time.FixedZone("WAT", 3600)
		}
		t.Date = date.In(loc).Format("02/01/2006")
		out = append(out, t)
	}
	if err := rows.Err(); err != nil {
		return nil, "", err
	}
	if len(out) == 0 {
		return nil, "", apperr.NotFound("Aucun billet pour cette réservation.")
	}
	return out, email, nil
}

func (h *Handlers) pdf(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	data, _, err := h.loadTicketData(r.Context(), id, p.UserID)
	if err != nil {
		return err
	}
	b, err := renderTicketsPDF(data)
	if err != nil {
		return err
	}
	w.Header().Set("Content-Type", "application/pdf")
	w.Header().Set("Content-Disposition", `attachment; filename="billets-yonwa.pdf"`)
	w.Header().Set("Cache-Control", "private, no-store")
	w.WriteHeader(http.StatusOK)
	_, err = w.Write(b)
	return err
}

func (h *Handlers) resendEmail(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	if _, _, err := h.loadTicketData(r.Context(), id, p.UserID); err != nil {
		return err
	}
	if err := h.sendTicketsEmail(r.Context(), id); err != nil {
		if err == mail.ErrNotConfigured {
			return apperr.NotConfigured("L'envoi d'e-mails n'est pas configuré.")
		}
		return apperr.BadGateway("Impossible d'envoyer l'e-mail pour le moment.")
	}
	return httpx.JSON(w, http.StatusAccepted, map[string]any{"sent": true})
}

func (h *Handlers) sendTicketsEmail(ctx context.Context, bookingID string) error {
	data, email, err := h.loadTicketData(ctx, bookingID, "")
	if err != nil {
		return err
	}
	if email == "" {
		return fmt.Errorf("aucune adresse e-mail pour la réservation %s", bookingID)
	}
	pdf, err := renderTicketsPDF(data)
	if err != nil {
		return err
	}
	t := data[0]
	body := fmt.Sprintf(`<div style="font-family:Arial,sans-serif;max-width:520px;margin:auto">
<h2 style="color:#c25a21">Ta réservation est confirmée 🎉</h2>
<p>Bonjour %s,</p>
<p>Voici ton billet pour <strong>%s</strong> (%s) le <strong>%s</strong>%s.</p>
<p>Présente le QR code du PDF joint à l'entrée. Il est personnel et n'est valable qu'une fois.</p>
<p style="color:#888;font-size:12px">Yonwa — l'expérience béninoise.</p></div>`,
		html.EscapeString(t.Holder), html.EscapeString(t.Title), html.EscapeString(t.City), t.Date,
		func() string {
			if t.Slot != "" {
				return " (" + html.EscapeString(t.Slot) + ")"
			}
			return ""
		}())
	return h.Mail.Send(ctx, mail.Message{
		To: email, Subject: "Ton billet Yonwa — " + t.Title, HTML: body,
		Text:           "Ta réservation pour " + t.Title + " est confirmée. Ton billet est en pièce jointe.",
		Attachments:    []mail.Attachment{{Filename: "billets-yonwa.pdf", ContentType: "application/pdf", Content: pdf}},
		IdempotencyKey: "tickets-" + bookingID + "-" + time.Now().UTC().Format("200601021504"),
	})
}
