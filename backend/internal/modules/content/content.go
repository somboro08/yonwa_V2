// Package content : contenus immersifs, événements, notifications, cartes à gratter, liste d'attente.
package content

import (
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

type Handlers struct{ *kit.Deps }

var (
	ruleWrite    = ratelimit.Rule{Name: "content_write", Limit: 60, Window: time.Minute}
	ruleComment  = ratelimit.Rule{Name: "content_comment", Limit: 15, Window: time.Minute, FailClosed: true}
	ruleView     = ratelimit.Rule{Name: "content_view", Limit: 120, Window: time.Minute}
	ruleScratch  = ratelimit.Rule{Name: "scratch_reveal", Limit: 10, Window: time.Minute, FailClosed: true}
	ruleWaitlist = ratelimit.Rule{Name: "waitlist", Limit: 5, Window: time.Hour, FailClosed: true}
)

func (h *Handlers) Routes(r *httpx.Router) {
	a, opt, w := h.Authed(), h.OptionalAuth(), h.Limit(ruleWrite)
	ip := func(rule ratelimit.Rule) httpx.Middleware { return httpx.RateLimit(h.Limiter, rule, httpx.ByIP(h.IP)) }

	// Immersif
	r.GET("/immersive", h.immersiveList, opt)
	r.GET("/immersive/{id}", h.immersiveGet, opt)
	r.POST("/immersive", h.immersiveCreate, a, auth.RequireArtisan(), w)
	r.PATCH("/immersive/{id}", h.immersiveUpdate, a, w)
	r.DELETE("/immersive/{id}", h.immersiveDelete, a, w)
	r.POST("/immersive/{id}/view", h.immersiveView, ip(ruleView))
	r.PUT("/immersive/{id}/reaction", h.toggle("immersive_content_reactions", "content_id", true), a, w)
	r.DELETE("/immersive/{id}/reaction", h.toggle("immersive_content_reactions", "content_id", false), a, w)
	r.PUT("/immersive/{id}/save", h.toggle("immersive_content_saves", "content_id", true), a, w)
	r.DELETE("/immersive/{id}/save", h.toggle("immersive_content_saves", "content_id", false), a, w)
	r.GET("/immersive/saved", h.immersiveSaved, a)
	r.GET("/immersive/{id}/comments", h.immersiveComments, opt)
	r.POST("/immersive/{id}/comments", h.immersiveComment, a, h.Limit(ruleComment))
	r.DELETE("/immersive/comments/{id}", h.immersiveCommentDelete, a, w)
	r.PUT("/immersive/comments/{id}/like", h.toggle("immersive_comment_likes", "comment_id", true), a, w)
	r.DELETE("/immersive/comments/{id}/like", h.toggle("immersive_comment_likes", "comment_id", false), a, w)

	// Événements
	r.GET("/events", h.events)
	r.GET("/events/{id}", h.event, opt)
	r.GET("/events/{id}/media", h.eventMedia)
	r.GET("/events/{id}/comments", h.eventComments)
	r.POST("/events/{id}/comments", h.eventComment, a, h.Limit(ruleComment))
	r.DELETE("/events/comments/{id}", h.eventCommentDelete, a, w)
	r.PUT("/events/{id}/like", h.eventToggle("event_likes", true), a, w)
	r.DELETE("/events/{id}/like", h.eventToggle("event_likes", false), a, w)
	r.PUT("/events/{id}/favorite", h.eventToggle("event_favorites", true), a, w)
	r.DELETE("/events/{id}/favorite", h.eventToggle("event_favorites", false), a, w)

	// Notifications
	r.GET("/notifications", h.notifications, a)
	r.POST("/notifications/read-all", h.readAll, a, w)
	r.POST("/notifications/{id}/read", h.readOne, a, w)

	// Cartes à gratter
	r.GET("/scratch-cards", h.scratchList, a)
	r.POST("/scratch-cards/{id}/reveal", h.scratchReveal, a, h.Limit(ruleScratch))

	// Liste d'attente (public)
	r.POST("/waitlist", h.waitlist, ip(ruleWaitlist))
}

// toggle ajoute/retire une ligne (user_id, <col>) ; l'idempotence est garantie par la clé primaire / l'absence.
func (h *Handlers) toggle(table, col string, add bool) httpx.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) error {
		p, _ := httpx.MustPrincipal(r)
		id, err := httpx.PathUUID(r, "id")
		if err != nil {
			return err
		}
		err = h.UserTx(r, func(tx db.Q) error {
			var e error
			if add {
				_, e = tx.Exec(r.Context(), "insert into public."+table+"("+col+", user_id) values ($1::uuid,$2::uuid) on conflict do nothing", id, p.UserID)
			} else {
				_, e = tx.Exec(r.Context(), "delete from public."+table+" where "+col+"=$1::uuid and user_id=$2::uuid", id, p.UserID)
			}
			return e
		})
		if err != nil {
			return err
		}
		return httpx.NoContent(w)
	}
}

func (h *Handlers) waitlist(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[struct {
		FirstName    string `json:"first_name"`
		LastName     string `json:"last_name"`
		Email        string `json:"email"`
		WhatsApp     string `json:"whatsapp"`
		Experience   string `json:"experience"`
		WantsUpdates *bool  `json:"wants_updates"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Len("first_name", strings.TrimSpace(in.FirstName), 1, 80)
	v.Len("last_name", strings.TrimSpace(in.LastName), 1, 80)
	v.Email("email", in.Email)
	v.Len("whatsapp", in.WhatsApp, 0, 30)
	v.Len("experience", strings.TrimSpace(in.Experience), 1, 200)
	if err := v.Err(); err != nil {
		return err
	}
	wants := true
	if in.WantsUpdates != nil {
		wants = *in.WantsUpdates
	}
	// Doublon d'e-mail : réponse identique (on ne révèle pas qui est déjà inscrit).
	_, err = h.DB.Service().Exec(r.Context(), `insert into public.waitlist_signups(first_name,last_name,email,whatsapp,experience,wants_updates)
		values (trim($1),trim($2),lower(trim($3)),nullif(trim($4),''),trim($5),$6) on conflict do nothing`,
		in.FirstName, in.LastName, in.Email, in.WhatsApp, in.Experience, wants)
	if err != nil {
		return err
	}
	return httpx.JSON(w, http.StatusAccepted, map[string]any{"ok": true})
}

func (h *Handlers) notifications(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	limit, offset := httpx.Page(r, 30, 100)
	where := ""
	if r.URL.Query().Get("unread") == "true" {
		where = " and not read"
	}
	rows, err := h.UserRows(r, "select * from public.notifications where user_id=$1::uuid"+where+" order by created_at desc limit $2 offset $3", p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) readAll(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	err := h.UserTx(r, func(tx db.Q) error {
		_, e := tx.Exec(r.Context(), "update public.notifications set read=true where user_id=$1::uuid and not read", p.UserID)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) readOne(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	err = h.UserTx(r, func(tx db.Q) error {
		_, e := tx.Exec(r.Context(), "update public.notifications set read=true where id=$1::uuid and user_id=$2::uuid and not read", id, p.UserID)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) scratchList(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, `select * from public.scratch_cards where user_id=$1::uuid and (expires_at is null or expires_at > now() or status <> 'UNSCRATCHED')
		order by created_at desc limit 50`, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) scratchReveal(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	// Tirage côté serveur (crypto/rand) : le client ne peut pas influencer la récompense.
	roll := float64(randInt(10000)) / 10000
	rewardType, value := "NONE", 0
	switch {
	case roll > 0.8:
		rewardType, value = "PERCENT_DISCOUNT", 10
	case roll > 0.5:
		rewardType, value = "FIXED_DISCOUNT", 1000
	}
	row, err := db.Row(r.Context(), h.DB.Service(), `update public.scratch_cards
		set status='REVEALED', reward_type=$3, reward_value=$4, revealed_at=now()
		where id=$1::uuid and user_id=$2::uuid and status='UNSCRATCHED' and (expires_at is null or expires_at > now())
		returning *`, id, p.UserID, rewardType, value)
	if err != nil {
		if apperr.From(err).Status == http.StatusNotFound {
			return apperr.Conflict("Cette carte est introuvable, expirée ou déjà grattée.")
		}
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}
