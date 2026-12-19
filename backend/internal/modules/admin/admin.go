// Package admin : back-office (candidatures, utilisateurs, retraits, remboursements, événements, carrousel, audit).
// Toutes les routes exigent le rôle admin (relu en base, mis en cache court) et les écritures sont journalisées.
package admin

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

var ruleAdmin = ratelimit.Rule{Name: "admin", Limit: 120, Window: time.Minute}

func (h *Handlers) Routes(r *httpx.Router) {
	g := r.Group("/admin", h.Authed(), auth.RequireAdmin(), h.Limit(ruleAdmin))

	g.GET("/stats", h.stats)
	g.GET("/audit", h.audit)

	g.GET("/applications", h.applications)
	g.GET("/applications/{id}", h.application)
	g.POST("/applications/{id}/review", h.review)

	g.GET("/users", h.users)
	g.PATCH("/users/{id}", h.updateUser)

	g.GET("/experiences", h.experiences)
	g.PATCH("/experiences/{id}", h.updateExperience)

	g.GET("/payouts", h.payouts)
	g.POST("/payouts/{id}/status", h.payoutStatus)
	g.GET("/refunds", h.refunds)
	g.POST("/refunds", h.createRefund)
	g.POST("/refunds/{id}/status", h.refundStatus)

	g.POST("/events", h.createEvent)
	g.PATCH("/events/{id}", h.updateEvent)
	g.DELETE("/events/{id}", h.deleteEvent)
	g.POST("/events/{id}/media", h.addEventMedia)
	g.DELETE("/event-media/{id}", h.deleteEventMedia)

	g.GET("/carousel", h.carouselList)
	g.POST("/carousel", h.carouselCreate)
	g.PATCH("/carousel/{id}", h.carouselUpdate)
	g.DELETE("/carousel/{id}", h.carouselDelete)

	g.GET("/coupons", h.coupons)
	g.POST("/coupons", h.createCoupon)
	g.DELETE("/coupons/{id}", h.deleteCoupon)
	g.POST("/scratch-cards", h.grantScratchCard)
}

func (h *Handlers) stats(w http.ResponseWriter, r *http.Request) error {
	row, err := db.Row(r.Context(), h.DB.Service(), `select
		(select count(*) from public.profiles) as users,
		(select count(*) from public.profiles where is_artisan) as artisans,
		(select count(*) from public.experiences where is_active) as experiences,
		(select count(*) from public.bookings where status='paid') as paid_bookings,
		(select coalesce(sum(total_fcfa),0) from public.bookings where status='paid' and payment_status in ('success','completed')) as revenue_fcfa,
		(select count(*) from public.artisan_applications where status in ('pending_review','on_hold')) as applications_waiting,
		(select count(*) from public.artisan_payout_requests where status in ('requested','processing')) as payouts_waiting,
		(select count(*) from public.tickets where status='USED') as tickets_used`)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) audit(w http.ResponseWriter, r *http.Request) error {
	a := &db.Args{}
	where := "true"
	if v := r.URL.Query().Get("action"); v != "" {
		where += " and action like " + a.Add(strings.NewReplacer(`%`, `\%`, `_`, `\_`).Replace(v)+"%")
	}
	if v := r.URL.Query().Get("actor_id"); v != "" {
		if !httpx.IsUUID(v) {
			return apperr.BadRequest("actor_id invalide.")
		}
		where += " and actor_id = " + a.Add(v) + "::uuid"
	}
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), "select * from public.api_audit_log where "+where+" order by created_at desc limit "+a.Add(limit)+" offset "+a.Add(offset), a.Values()...)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) applications(w http.ResponseWriter, r *http.Request) error {
	status := r.URL.Query().Get("status")
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select a.*, p.display_name, p.email from public.artisan_applications a
		left join public.profiles p on p.id=a.user_id where ($1 = '' or a.status = $1) and a.status <> 'draft'
		order by a.submitted_at desc nulls last limit $2 offset $3`, status, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) application(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), `select a.*, p.display_name, p.email,
		(select coalesce(jsonb_agg(to_jsonb(m) order by m.created_at), '[]'::jsonb) from public.artisan_application_messages m where m.application_id=a.id) as messages
		from public.artisan_applications a left join public.profiles p on p.id=a.user_id where a.id=$1::uuid`, id)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) review(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		Status  string `json:"status"`
		Message string `json:"message"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Check(in.Status == "on_hold" || in.Status == "approved" || in.Status == "rejected", "status", "on_hold, approved ou rejected.")
	v.Len("message", strings.TrimSpace(in.Message), 1, 2000)
	if err := v.Err(); err != nil {
		return err
	}
	var row []byte
	// exécuté avec l'identité de l'admin : la fonction SQL revérifie le rôle et notifie le candidat
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "select * from public.review_artisan_application($1::uuid,$2,$3)", id, in.Status, in.Message)
		return e
	})
	if err != nil {
		return err
	}
	var target string
	_ = h.DB.Service().QueryRow(r.Context(), "select user_id::text from public.artisan_applications where id=$1::uuid", id).Scan(&target)
	if target != "" {
		h.Guard.InvalidateRoles(target)
	}
	h.Audit.Record(r, "admin.application.review", "artisan_application", id, map[string]any{"status": in.Status, "reviewer": p.UserID})
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) users(w http.ResponseWriter, r *http.Request) error {
	a := &db.Args{}
	where := "true"
	if q := strings.TrimSpace(r.URL.Query().Get("q")); q != "" {
		if len(q) > 80 {
			q = q[:80]
		}
		esc := "%" + strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`).Replace(strings.ToLower(q)) + "%"
		where = "(lower(display_name) like " + a.Add(esc) + " or lower(email) like " + a.Add(esc) + ")"
	}
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), "select id, display_name, email, phone, avatar_url, is_artisan, is_admin, created_at from public.profiles where "+where+
		" order by created_at desc limit "+a.Add(limit)+" offset "+a.Add(offset), a.Values()...)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) updateUser(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		IsArtisan *bool `json:"is_artisan"`
		IsAdmin   *bool `json:"is_admin"`
	}](r)
	if err != nil {
		return err
	}
	if in.IsAdmin != nil && !*in.IsAdmin && id == p.UserID {
		return apperr.Conflict("Tu ne peux pas retirer ton propre rôle d'administrateur.")
	}
	f := map[string]any{}
	if in.IsArtisan != nil {
		f["is_artisan"] = *in.IsArtisan
	}
	if in.IsAdmin != nil {
		f["is_admin"] = *in.IsAdmin
	}
	a := &db.Args{}
	set, err := db.SetClause(f, map[string]string{"is_artisan": "::bool", "is_admin": "::bool"}, a)
	if err != nil {
		return err
	}
	var row []byte
	err = h.DB.Tx(r.Context(), func(tx db.Q) error {
		if _, e := tx.Exec(r.Context(), "select set_config('request.jwt.claim.role','service_role',true)"); e != nil {
			return e
		}
		var e error
		row, e = db.Row(r.Context(), tx, "update public.profiles set "+set+" where id="+a.Add(id)+"::uuid returning id, display_name, email, is_artisan, is_admin", a.Values()...)
		return e
	})
	if err != nil {
		return err
	}
	h.Guard.InvalidateRoles(id)
	h.Audit.Record(r, "admin.user.update", "profile", id, f)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) experiences(w http.ResponseWriter, r *http.Request) error {
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Service(), `select e.id, e.title, e.city, e.category, e.price_fcfa, e.is_active, e.guide_id, e.guide_name, e.rating, e.created_at
		from public.experiences e order by e.created_at desc limit $1 offset $2`, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) updateExperience(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		IsActive *bool `json:"is_active"`
	}](r)
	if err != nil {
		return err
	}
	if in.IsActive == nil {
		return apperr.BadRequest("is_active est obligatoire.")
	}
	row, err := db.Row(r.Context(), h.DB.Service(), "update public.experiences set is_active=$2 where id=$1::uuid returning id, title, is_active", id, *in.IsActive)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.experience.update", "experience", id, map[string]any{"is_active": *in.IsActive})
	return httpx.Raw(w, http.StatusOK, row)
}
