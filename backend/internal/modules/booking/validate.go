package booking

import (
	"encoding/json"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

func decodeInner(raw json.RawMessage, key string, v any) error {
	var m map[string]json.RawMessage
	if err := json.Unmarshal(raw, &m); err != nil {
		return err
	}
	return json.Unmarshal(m[key], v)
}

// validate contrôle un billet à l'entrée : réservé au guide de l'expérience, à l'artisan du créneau et aux admins.
// La consommation est atomique : deux scans simultanés ne peuvent pas valider le même billet.
func (h *Handlers) validate(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[struct {
		QRToken    string `json:"qr_token"`
		TicketCode string `json:"ticket_code"`
	}](r)
	if err != nil {
		return err
	}
	qr, code := strings.TrimSpace(in.QRToken), strings.ToUpper(strings.TrimSpace(in.TicketCode))
	if (qr == "") == (code == "") {
		return apperr.BadRequest("Fournis exactement un qr_token ou un ticket_code.")
	}
	if len(qr) > 200 || len(code) > 40 {
		return apperr.BadRequest("Billet invalide.")
	}

	var out map[string]any
	err = h.DB.Tx(r.Context(), func(tx db.Q) error {
		ctx := r.Context()
		if _, e := tx.Exec(ctx, "select set_config('request.jwt.claim.role','service_role',true)"); e != nil {
			return e
		}
		var (
			id, status, title, holder string
			validFrom, validUntil     *time.Time
			authorized                bool
		)
		where, arg := "t.qr_token = $2", any(qr)
		if code != "" {
			where, arg = "t.ticket_code = $2", code
		}
		e := tx.QueryRow(ctx, `select t.id::text, t.status, b.experience_title, b.full_name, t.valid_from, t.valid_until,
			(ex.guide_id = $1::uuid or ts.artisan_id = $1::uuid or $3) as authorized
			from public.tickets t
			join public.bookings b on b.id = t.booking_id
			join public.experiences ex on ex.id = t.experience_id
			left join public.time_slots ts on ts.id = b.time_slot_id
			where `+where+` for update of t`, p.UserID, arg, p.IsAdmin).
			Scan(&id, &status, &title, &holder, &validFrom, &validUntil, &authorized)
		if e == pgx.ErrNoRows {
			return apperr.NotFound("Billet introuvable.")
		}
		if e != nil {
			return e
		}
		if !authorized {
			// on ne révèle rien sur le billet à un tiers
			return apperr.NotFound("Billet introuvable.")
		}
		log := func(action string) error {
			_, e := tx.Exec(ctx, "insert into public.ticket_access_logs(ticket_id, action, acted_by) values ($1::uuid,$2,$3::uuid)", id, action, p.UserID)
			return e
		}
		now := time.Now()
		reject := func(msg string) error {
			if e := log("REJECTED"); e != nil {
				return e
			}
			out = map[string]any{"valid": false, "message": msg, "status": status, "ticket_id": id}
			return nil
		}
		switch status {
		case "USED":
			return reject("Ce ticket a déjà été utilisé.")
		case "CANCELLED":
			return reject("Ce ticket a été annulé.")
		case "EXPIRED":
			return reject("Ce ticket a expiré.")
		case "VALID":
		default:
			return reject("Ce ticket n'est pas valide.")
		}
		if validFrom != nil && now.Before(*validFrom) {
			return reject("Ce ticket n'est pas encore valable.")
		}
		if validUntil != nil && now.After(*validUntil) {
			if _, e := tx.Exec(ctx, "update public.tickets set status='EXPIRED' where id=$1::uuid and status='VALID'", id); e != nil {
				return e
			}
			status = "EXPIRED"
			return reject("Ce ticket a expiré.")
		}
		tag, e := tx.Exec(ctx, "update public.tickets set status='USED', used_at=now(), checked_in_by=$2::uuid where id=$1::uuid and status='VALID'", id, p.UserID)
		if e != nil {
			return e
		}
		if tag.RowsAffected() == 0 {
			return reject("Ce ticket a déjà été utilisé.")
		}
		if e := log("VALIDATED"); e != nil {
			return e
		}
		out = map[string]any{"valid": true, "message": "Billet validé.", "ticket_id": id, "experience_title": title, "holder": holder}
		return nil
	})
	if err != nil {
		return err
	}
	if v, _ := out["valid"].(bool); v {
		h.Audit.Record(r, "ticket.validate", "ticket", out["ticket_id"].(string), nil)
	}
	return httpx.JSON(w, http.StatusOK, out)
}
