package admin

import (
	"net/http"
	"strings"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

func (h *Handlers) payouts(w http.ResponseWriter, r *http.Request) error {
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select w.*, p.display_name as artisan_name from public.artisan_payout_requests w
		left join public.profiles p on p.id=w.artisan_id where ($1 = '' or w.status=$1) order by w.created_at desc limit $2 offset $3`,
		r.URL.Query().Get("status"), limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

// Transitions autorisées : requested → processing|rejected ; processing → paid|rejected.
var payoutNext = map[string][]string{"requested": {"processing", "rejected"}, "processing": {"paid", "rejected"}}
var refundNext = map[string][]string{"requested": {"processing", "rejected"}, "processing": {"completed", "rejected"}}

func allowed(m map[string][]string, from, to string) bool {
	for _, s := range m[from] {
		if s == to {
			return true
		}
	}
	return false
}

type statusIn struct {
	Status      string `json:"status"`
	AdminMsg    string `json:"admin_message"`
	ProviderRef string `json:"provider_reference"`
}

func (h *Handlers) transition(w http.ResponseWriter, r *http.Request, table, entity string, next map[string][]string, ownerCol, doneStatus, doneCol, notifyTitle string) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[statusIn](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Len("admin_message", in.AdminMsg, 0, 1000)
	v.Len("provider_reference", in.ProviderRef, 0, 120)
	if err := v.Err(); err != nil {
		return err
	}
	var row []byte
	var owner, from string
	err = h.DB.Tx(r.Context(), func(tx db.Q) error {
		ctx := r.Context()
		if e := tx.QueryRow(ctx, "select status, "+ownerCol+"::text from public."+table+" where id=$1::uuid for update", id).Scan(&from, &owner); e != nil {
			return apperr.NotFound("Introuvable.")
		}
		if !allowed(next, from, in.Status) {
			return apperr.Conflict("Transition impossible : " + from + " → " + in.Status + ".")
		}
		extra := ""
		if in.Status == doneStatus {
			extra = ", " + doneCol + " = now()"
		}
		var e error
		row, e = db.Row(ctx, tx, "update public."+table+" set status=$2, admin_message=coalesce(nullif($3,''), admin_message), provider_reference=coalesce(nullif($4,''), provider_reference), updated_at=now()"+extra+" where id=$1::uuid returning *",
			id, in.Status, in.AdminMsg, in.ProviderRef)
		return e
	})
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin."+entity+"."+in.Status, entity, id, map[string]any{"from": from})
	h.Notify(r.Context(), owner, entity, notifyTitle, strings.TrimSpace("Statut : "+in.Status+". "+in.AdminMsg), map[string]any{"id": id, "status": in.Status})
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) payoutStatus(w http.ResponseWriter, r *http.Request) error {
	return h.transition(w, r, "artisan_payout_requests", "payout", payoutNext, "artisan_id", "paid", "paid_at", "Retrait mis à jour")
}

func (h *Handlers) refundStatus(w http.ResponseWriter, r *http.Request) error {
	return h.transition(w, r, "booking_refunds", "refund", refundNext, "customer_id", "completed", "completed_at", "Remboursement mis à jour")
}

func (h *Handlers) refunds(w http.ResponseWriter, r *http.Request) error {
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), "select * from public.booking_refunds where ($1 = '' or status=$1) order by created_at desc limit $2 offset $3",
		r.URL.Query().Get("status"), limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) createRefund(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[struct {
		BookingID  string `json:"booking_id"`
		AmountFCFA int    `json:"amount_fcfa"`
		Reason     string `json:"reason"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.UUID("booking_id", in.BookingID)
	v.Check(in.AmountFCFA > 0, "amount_fcfa", "Montant invalide.")
	v.Len("reason", in.Reason, 3, 500)
	if err := v.Err(); err != nil {
		return err
	}
	var row []byte
	err = h.DB.Tx(r.Context(), func(tx db.Q) error {
		ctx := r.Context()
		// le total remboursé (hors refus) ne peut pas dépasser le montant payé
		var paid, already int
		var customer, artisan string
		e := tx.QueryRow(ctx, `select b.total_fcfa, b.user_id::text, e.guide_id::text,
			coalesce((select sum(r.amount_fcfa) from public.booking_refunds r where r.booking_id=b.id and r.status <> 'rejected'),0)
			from public.bookings b join public.experiences e on e.id=b.experience_id where b.id=$1::uuid and b.status='paid' for update of b`, in.BookingID).
			Scan(&paid, &customer, &artisan, &already)
		if e != nil {
			return apperr.NotFound("Réservation payée introuvable.")
		}
		if already+in.AmountFCFA > paid {
			return apperr.Conflict("Le total remboursé dépasserait le montant payé.")
		}
		row, e = db.Row(ctx, tx, `insert into public.booking_refunds(booking_id, artisan_id, customer_id, amount_fcfa, reason, status)
			values ($1::uuid,$2::uuid,$3::uuid,$4,$5,'requested') returning *`, in.BookingID, artisan, customer, in.AmountFCFA, strings.TrimSpace(in.Reason))
		return e
	})
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.refund.create", "booking", in.BookingID, map[string]any{"amount": in.AmountFCFA})
	return httpx.Raw(w, http.StatusCreated, row)
}
