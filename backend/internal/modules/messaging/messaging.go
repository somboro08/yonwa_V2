// Package messaging : conversations client ↔ artisan, messages, pièces jointes, billets partagés, flux temps réel (SSE).
package messaging

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
)

type Handlers struct {
	*kit.Deps
	Signer *seal.Signer
}

var (
	ruleSend   = ratelimit.Rule{Name: "chat_send", Limit: 40, Window: time.Minute, FailClosed: true}
	ruleStream = ratelimit.Rule{Name: "chat_stream", Limit: 30, Window: time.Minute}
)

const streamAudience = "chat-stream"

func (h *Handlers) Routes(r *httpx.Router) {
	a := h.Authed()
	r.GET("/conversations", h.list, a)
	r.POST("/conversations", h.open, a, h.Limit(ruleSend))
	r.GET("/conversations/{id}/messages", h.messages, a)
	r.POST("/conversations/{id}/messages", h.send, a, h.Limit(ruleSend))
	r.POST("/conversations/{id}/read", h.markRead, a)
	r.POST("/conversations/{id}/stream-ticket", h.streamTicket, a, h.Limit(ruleStream))
	// EventSource n'envoie pas d'en-tête Authorization : le flux s'ouvre avec un ticket court signé.
	r.GET("/conversations/{id}/stream", h.stream, httpx.RateLimit(h.Limiter, ruleStream, httpx.ByIP(h.IP)))
}

func (h *Handlers) list(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, `select c.*, (select count(*) from public.messages m
			where m.conversation_id = c.id and m.receiver_id = $1::uuid and not m.read) as unread_count
		from public.conversations c
		where c.participant_one = $1::uuid or c.participant_two = $1::uuid
		order by c.last_message_at desc nulls last`, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

// open crée (ou retrouve) la conversation entre le client et le guide d'une expérience.
func (h *Handlers) open(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[struct {
		ExperienceID string `json:"experience_id"`
		BookingID    string `json:"booking_id"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.UUID("experience_id", in.ExperienceID)
	if in.BookingID != "" {
		v.UUID("booking_id", in.BookingID)
	}
	if err := v.Err(); err != nil {
		return err
	}
	var row json.RawMessage
	status := http.StatusOK
	err = h.UserTx(r, func(tx db.Q) error {
		ctx := r.Context()
		var guide, title, guideName string
		var avatar *string
		e := tx.QueryRow(ctx, `select e.guide_id::text, e.title, coalesce(p.display_name, e.guide_name, 'Guide'), p.avatar_url
			from public.experiences e left join public.profiles p on p.id = e.guide_id where e.id = $1::uuid`, in.ExperienceID).
			Scan(&guide, &title, &guideName, &avatar)
		if e != nil {
			return apperr.NotFound("Expérience introuvable.")
		}
		if guide == p.UserID {
			return apperr.BadRequest("Tu ne peux pas t'écrire à toi-même.")
		}
		row, e = db.Row(ctx, tx, `select * from public.conversations where participant_one=$1::uuid and participant_two=$2::uuid and experience_id=$3::uuid limit 1`,
			p.UserID, guide, in.ExperienceID)
		if e == nil {
			return nil
		}
		if apperr.From(e).Status != http.StatusNotFound {
			return e
		}
		status = http.StatusCreated
		var booking any
		if in.BookingID != "" {
			booking = in.BookingID
		}
		row, e = db.Row(ctx, tx, `insert into public.conversations
			(booking_id, experience_id, experience_title, participant_one, participant_two, participant_two_name, participant_two_avatar)
			values ($1::uuid, $2::uuid, $3, $4::uuid, $5::uuid, $6, $7) returning *`,
			booking, in.ExperienceID, title, p.UserID, guide, guideName, avatar)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, status, row)
}

// member renvoie l'autre participant ; 404 si l'appelant n'est pas dans la conversation.
func (h *Handlers) member(ctx context.Context, convID, userID string) (other string, err error) {
	var one, two string
	e := h.DB.Service().QueryRow(ctx, "select participant_one::text, participant_two::text from public.conversations where id=$1::uuid", convID).Scan(&one, &two)
	if e != nil || (one != userID && two != userID) {
		return "", apperr.NotFound("Conversation introuvable.")
	}
	if one == userID {
		return two, nil
	}
	return one, nil
}

func (h *Handlers) messages(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	if _, err := h.member(r.Context(), id, p.UserID); err != nil {
		return err
	}
	limit, _ := httpx.Page(r, 50, 200)
	var before any
	if b := r.URL.Query().Get("before"); b != "" {
		if _, e := time.Parse(time.RFC3339Nano, b); e != nil {
			return apperr.BadRequest("before doit être un horodatage RFC 3339.")
		}
		before = b
	}
	// plus récents d'abord (curseur « before »), le client inverse l'ordre d'affichage
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select * from public.messages
		where conversation_id=$1::uuid and ($2::timestamptz is null or created_at < $2::timestamptz)
		order by created_at desc limit $3`, id, before, limit)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

type sendIn struct {
	Content        string `json:"content"`
	AttachmentPath string `json:"attachment_path"`
	AttachmentName string `json:"attachment_name"`
	AttachmentMIME string `json:"attachment_mime_type"`
	TicketID       string `json:"ticket_id"`
}

func (h *Handlers) send(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[sendIn](r)
	if err != nil {
		return err
	}
	in.Content = strings.TrimSpace(in.Content)
	v := httpx.NewValidator()
	v.Len("content", in.Content, 0, 4000)
	v.Check(in.Content != "" || in.AttachmentPath != "" || in.TicketID != "", "content", "Message vide.")
	v.Len("attachment_name", in.AttachmentName, 0, 200)
	v.Len("attachment_mime_type", in.AttachmentMIME, 0, 100)
	if in.TicketID != "" {
		v.UUID("ticket_id", in.TicketID)
	}
	if err := v.Err(); err != nil {
		return err
	}
	ctx := r.Context()
	other, err := h.member(ctx, id, p.UserID)
	if err != nil {
		return err
	}
	meta := map[string]any{}
	if in.AttachmentPath != "" {
		// la pièce jointe doit être dans le dossier de l'expéditeur et exister réellement
		if !strings.HasPrefix(in.AttachmentPath, p.UserID+"/") || strings.Contains(in.AttachmentPath, "..") {
			return apperr.BadRequest("Pièce jointe invalide.")
		}
		if _, e := h.Storage.Provider("chat-attachments").Stat(ctx, "chat-attachments", in.AttachmentPath); e != nil {
			return apperr.BadRequest("Pièce jointe introuvable : envoie d'abord le fichier.")
		}
	}
	if in.TicketID != "" {
		// le jeton QR est lu en base (jamais fourni par le client) et seulement pour le propriétaire du billet
		var code, qr, title string
		e := h.DB.Service().QueryRow(ctx, `select t.ticket_code, t.qr_token, b.experience_title from public.tickets t
			join public.bookings b on b.id=t.booking_id where t.id=$1::uuid and t.purchaser_user_id=$2::uuid and t.status='VALID'`, in.TicketID, p.UserID).
			Scan(&code, &qr, &title)
		if e != nil {
			return apperr.Forbidden("Tu ne peux partager que tes propres billets valides.")
		}
		meta = map[string]any{"kind": "ticket", "ticket_id": in.TicketID, "ticket_code": code, "qr_token": qr, "experience_title": title}
	}
	metaJSON, _ := json.Marshal(meta)
	var row json.RawMessage
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(ctx, tx, `insert into public.messages
			(conversation_id, sender_id, receiver_id, content, attachment_path, attachment_name, attachment_mime_type, attachment_metadata)
			values ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7, $8::jsonb) returning *`,
			id, p.UserID, other, in.Content, nilStr(in.AttachmentPath), nilStr(in.AttachmentName), nilStr(in.AttachmentMIME), string(metaJSON))
		return e
	})
	if err != nil {
		return err
	}
	preview := in.Content
	if preview == "" {
		preview = "📎 Pièce jointe"
	}
	if len([]rune(preview)) > 120 {
		preview = string([]rune(preview)[:120])
	}
	_, _ = h.DB.Service().Exec(ctx, "update public.conversations set last_message=$2, last_message_at=now() where id=$1::uuid", id, preview)
	h.Notify(ctx, other, "message", "Nouveau message", preview, map[string]any{"conversation_id": id})
	return httpx.Raw(w, http.StatusCreated, row)
}

func nilStr(s string) any {
	if s == "" {
		return nil
	}
	return s
}

func (h *Handlers) markRead(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	if _, err := h.member(r.Context(), id, p.UserID); err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), "update public.messages set read = true where conversation_id=$1::uuid and receiver_id=$2::uuid and not read", id, p.UserID)
		n = tag.RowsAffected()
		return e
	})
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"marked": n})
}

func (h *Handlers) streamTicket(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	p, _ := httpx.MustPrincipal(r)
	if _, err := h.member(r.Context(), id, p.UserID); err != nil {
		return err
	}
	tok, c, err := h.Signer.Sign(streamAudience, p.UserID, 2*time.Minute, map[string]string{"conversation_id": id})
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusOK, map[string]any{"ticket": tok, "expires_at": time.Unix(c.Expires, 0).UTC()})
}

// stream : flux SSE. Les nouveaux messages sont lus par sondage (2 s) : simple, sans état partagé,
// et compatible avec un pooler de connexions. Le client se reconnecte avec ?after=<created_at>.
func (h *Handlers) stream(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	claims, err := h.Signer.Verify(r.URL.Query().Get("ticket"), streamAudience)
	if err != nil {
		return apperr.Unauthorized("Ticket de flux invalide ou expiré.")
	}
	var d map[string]string
	_ = json.Unmarshal(claims.Data, &d)
	if d["conversation_id"] != id {
		return apperr.Forbidden("Ticket non valable pour cette conversation.")
	}
	if _, err := h.member(r.Context(), id, claims.Subject); err != nil {
		return err
	}
	fl, ok := w.(http.Flusher)
	if !ok {
		return apperr.Internal(fmt.Errorf("flux SSE non pris en charge"))
	}
	after := time.Now().UTC()
	if a := r.URL.Query().Get("after"); a != "" {
		t, e := time.Parse(time.RFC3339Nano, a)
		if e != nil {
			return apperr.BadRequest("after doit être un horodatage RFC 3339.")
		}
		after = t
	}
	hd := w.Header()
	hd.Set("Content-Type", "text/event-stream")
	hd.Set("Cache-Control", "no-cache, no-transform")
	hd.Set("X-Accel-Buffering", "no")
	w.WriteHeader(http.StatusOK)
	fmt.Fprint(w, "retry: 3000\n\n")
	fl.Flush()

	ctx, cancel := context.WithTimeout(r.Context(), 10*time.Minute)
	defer cancel()
	poll, beat := time.NewTicker(2*time.Second), time.NewTicker(20*time.Second)
	defer poll.Stop()
	defer beat.Stop()
	for {
		select {
		case <-ctx.Done():
			return nil
		case <-beat.C:
			fmt.Fprint(w, ": ping\n\n")
			fl.Flush()
		case <-poll.C:
			rows, e := h.DB.Read().Query(ctx, `select to_jsonb(m)::text, m.created_at from public.messages m
				where m.conversation_id=$1::uuid and m.created_at > $2 order by m.created_at limit 100`, id, after)
			if e != nil {
				continue
			}
			for rows.Next() {
				var js string
				var ts time.Time
				if rows.Scan(&js, &ts) == nil {
					fmt.Fprintf(w, "id: %s\nevent: message\ndata: %s\n\n", ts.UTC().Format(time.RFC3339Nano), js)
					after = ts
				}
			}
			rows.Close()
			fl.Flush()
		}
	}
}
