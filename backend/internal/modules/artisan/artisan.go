// Package artisan : candidature artisan, finances (solde, retraits, remboursements).
package artisan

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
	ruleWrite  = ratelimit.Rule{Name: "artisan_write", Limit: 30, Window: time.Minute}
	rulePayout = ratelimit.Rule{Name: "artisan_payout", Limit: 5, Window: time.Hour, FailClosed: true}
)

func (h *Handlers) Routes(r *httpx.Router) {
	a, w := h.Authed(), h.Limit(ruleWrite)
	art := auth.RequireArtisan()

	r.GET("/artisan/application", h.application, a)
	r.PUT("/artisan/application", h.saveApplication, a, w)
	r.POST("/artisan/application/submit", h.submit, a, h.Limit(rulePayout))
	r.GET("/artisan/application/messages", h.applicationMessages, a)

	r.GET("/artisan/finance", h.finance, a, art)
	r.GET("/artisan/payouts", h.payouts, a, art)
	r.POST("/artisan/payouts", h.requestPayout, a, art, h.Limit(rulePayout), h.Idem)
	r.GET("/artisan/refunds", h.refunds, a, art)
}

func (h *Handlers) application(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, "select * from public.artisan_applications where user_id=$1::uuid order by created_at desc limit 1", p.UserID)
	if err != nil {
		return err
	}
	if string(rows) == "[]" {
		return httpx.Raw(w, http.StatusOK, []byte("null"))
	}
	row, err := h.UserRow(r, "select * from public.artisan_applications where user_id=$1::uuid order by created_at desc limit 1", p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

type appIn struct {
	CurrentStep         *int      `json:"current_step"`
	ActivityName        *string   `json:"activity_name"`
	ActivityType        *string   `json:"activity_type"`
	ActivityDescription *string   `json:"activity_description"`
	ActivityYears       *int      `json:"activity_years"`
	ManagerFullName     *string   `json:"manager_full_name"`
	ManagerRole         *string   `json:"manager_role"`
	ManagerPhone        *string   `json:"manager_phone"`
	ManagerEmail        *string   `json:"manager_email"`
	BusinessAddress     *string   `json:"business_address"`
	City                *string   `json:"city"`
	District            *string   `json:"district"`
	ActivityLocation    *string   `json:"activity_location"`
	Latitude            *float64  `json:"latitude"`
	Longitude           *float64  `json:"longitude"`
	UnitPriceFCFA       *int      `json:"unit_price_fcfa"`
	UnitLabel           *string   `json:"unit_label"`
	Duration            *string   `json:"duration"`
	GroupSize           *string   `json:"group_size"`
	Audience            *string   `json:"audience"`
	Availability        any       `json:"availability"`
	MediaPaths          *[]string `json:"media_paths"`
	IdentityDocPath     *string   `json:"identity_document_path"`
}

func (h *Handlers) saveApplication(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[appIn](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	str := func(name string, s *string, max int) {
		if s != nil {
			v.Len(name, *s, 0, max)
		}
	}
	str("activity_name", in.ActivityName, 120)
	str("activity_type", in.ActivityType, 80)
	str("activity_description", in.ActivityDescription, 4000)
	str("manager_full_name", in.ManagerFullName, 120)
	str("manager_role", in.ManagerRole, 80)
	str("manager_phone", in.ManagerPhone, 30)
	str("manager_email", in.ManagerEmail, 200)
	str("business_address", in.BusinessAddress, 300)
	str("city", in.City, 80)
	str("district", in.District, 80)
	str("activity_location", in.ActivityLocation, 300)
	str("unit_label", in.UnitLabel, 60)
	str("duration", in.Duration, 60)
	str("group_size", in.GroupSize, 60)
	str("audience", in.Audience, 200)
	if in.CurrentStep != nil {
		v.Check(*in.CurrentStep >= 1 && *in.CurrentStep <= 5, "current_step", "Étape invalide.")
	}
	if in.UnitPriceFCFA != nil {
		v.Check(*in.UnitPriceFCFA >= 0 && *in.UnitPriceFCFA <= 10_000_000, "unit_price_fcfa", "Prix invalide.")
	}
	owns := func(name, path string) {
		v.Check(strings.HasPrefix(path, p.UserID+"/") && !strings.Contains(path, ".."), name, "Fichier invalide : il doit être dans ton dossier.")
	}
	if in.IdentityDocPath != nil && *in.IdentityDocPath != "" {
		owns("identity_document_path", *in.IdentityDocPath)
	}
	if in.MediaPaths != nil {
		v.Check(len(*in.MediaPaths) <= 12, "media_paths", "12 médias maximum.")
		for _, m := range *in.MediaPaths {
			owns("media_paths", m)
		}
	}
	if err := v.Err(); err != nil {
		return err
	}

	f := map[string]any{}
	put := func(k string, val any, ok bool) {
		if ok {
			f[k] = val
		}
	}
	s := func(x *string) any {
		if x == nil {
			return nil
		}
		return strings.TrimSpace(*x)
	}
	put("current_step", in.CurrentStep, in.CurrentStep != nil)
	put("activity_name", s(in.ActivityName), in.ActivityName != nil)
	put("activity_type", s(in.ActivityType), in.ActivityType != nil)
	put("activity_description", s(in.ActivityDescription), in.ActivityDescription != nil)
	put("activity_years", in.ActivityYears, in.ActivityYears != nil)
	put("manager_full_name", s(in.ManagerFullName), in.ManagerFullName != nil)
	put("manager_role", s(in.ManagerRole), in.ManagerRole != nil)
	put("manager_phone", s(in.ManagerPhone), in.ManagerPhone != nil)
	put("manager_email", s(in.ManagerEmail), in.ManagerEmail != nil)
	put("business_address", s(in.BusinessAddress), in.BusinessAddress != nil)
	put("city", s(in.City), in.City != nil)
	put("district", s(in.District), in.District != nil)
	put("activity_location", s(in.ActivityLocation), in.ActivityLocation != nil)
	put("latitude", in.Latitude, in.Latitude != nil)
	put("longitude", in.Longitude, in.Longitude != nil)
	put("unit_price_fcfa", in.UnitPriceFCFA, in.UnitPriceFCFA != nil)
	put("unit_label", s(in.UnitLabel), in.UnitLabel != nil)
	put("duration", s(in.Duration), in.Duration != nil)
	put("group_size", s(in.GroupSize), in.GroupSize != nil)
	put("audience", s(in.Audience), in.Audience != nil)
	put("availability", in.Availability, in.Availability != nil)
	put("media_paths", in.MediaPaths, in.MediaPaths != nil)
	put("identity_document_path", s(in.IdentityDocPath), in.IdentityDocPath != nil)

	allowed := map[string]string{"current_step": "::smallint", "activity_name": "", "activity_type": "", "activity_description": "",
		"activity_years": "::int", "manager_full_name": "", "manager_role": "", "manager_phone": "", "manager_email": "", "business_address": "",
		"city": "", "district": "", "activity_location": "", "latitude": "::float8", "longitude": "::float8", "unit_price_fcfa": "::int",
		"unit_label": "", "duration": "", "group_size": "", "audience": "", "availability": "::jsonb", "media_paths": "::text[]", "identity_document_path": ""}

	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		ctx := r.Context()
		var existing string
		e := tx.QueryRow(ctx, "select id::text from public.artisan_applications where user_id=$1::uuid order by created_at desc limit 1", p.UserID).Scan(&existing)
		if e != nil {
			// première sauvegarde : création du brouillon puis mise à jour des champs
			if _, e := tx.Exec(ctx, "insert into public.artisan_applications(user_id, status) values ($1::uuid, 'draft')", p.UserID); e != nil {
				return e
			}
			if e := tx.QueryRow(ctx, "select id::text from public.artisan_applications where user_id=$1::uuid order by created_at desc limit 1", p.UserID).Scan(&existing); e != nil {
				return e
			}
		}
		if len(f) == 0 {
			var e error
			row, e = db.Row(ctx, tx, "select * from public.artisan_applications where id=$1::uuid", existing)
			return e
		}
		a := &db.Args{}
		set, e := db.SetClause(f, allowed, a)
		if e != nil {
			return e
		}
		row, e = db.Row(ctx, tx, "update public.artisan_applications set "+set+" where id="+a.Add(existing)+"::uuid and user_id="+a.Add(p.UserID)+"::uuid returning *", a.Values()...)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) submit(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	var row []byte
	err := h.UserTx(r, func(tx db.Q) error {
		var e error
		// le trigger guard_artisan_application_write valide tous les champs requis (messages en français)
		row, e = db.Row(r.Context(), tx, "update public.artisan_applications set status='pending_review' where user_id=$1::uuid and status='draft' returning *", p.UserID)
		return e
	})
	if err != nil {
		if apperr.From(err).Status == http.StatusNotFound {
			return apperr.Conflict("Aucun brouillon à envoyer.")
		}
		return err
	}
	h.Audit.Record(r, "artisan.application.submit", "artisan_application", "", nil)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) applicationMessages(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, `select m.* from public.artisan_application_messages m
		join public.artisan_applications a on a.id=m.application_id where a.user_id=$1::uuid order by m.created_at`, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

// finance : mêmes règles que la fonction request_artisan_payout (seuls les paiements réels comptent ;
// les paiements simulés ne créditent jamais l'artisan).
func (h *Handlers) finance(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	row, err := db.Row(r.Context(), h.DB.Service(), `select
		coalesce((select sum(b.total_fcfa) from public.bookings b join public.experiences e on e.id=b.experience_id
			where e.guide_id=$1::uuid and b.status='paid' and b.payment_status in ('success','completed')),0)::bigint as gross_fcfa,
		coalesce((select sum(b.total_fcfa) from public.bookings b join public.experiences e on e.id=b.experience_id
			where e.guide_id=$1::uuid and b.status='paid' and b.payment_status = 'simulated'),0)::bigint as simulated_fcfa,
		coalesce((select sum(b.total_fcfa) from public.bookings b join public.experiences e on e.id=b.experience_id
			where e.guide_id=$1::uuid and lower(b.status)='pending'),0)::bigint as pending_fcfa,
		coalesce((select sum(r.amount_fcfa) from public.booking_refunds r where r.artisan_id=$1::uuid and r.status='completed'),0)::bigint as refunded_fcfa,
		coalesce((select sum(w.amount_fcfa) from public.artisan_payout_requests w where w.artisan_id=$1::uuid and w.status in ('requested','processing')),0)::bigint as payout_pending_fcfa,
		coalesce((select sum(w.amount_fcfa) from public.artisan_payout_requests w where w.artisan_id=$1::uuid and w.status='paid'),0)::bigint as paid_out_fcfa,
		(coalesce((select sum(b.total_fcfa) from public.bookings b join public.experiences e on e.id=b.experience_id
			where e.guide_id=$1::uuid and b.status='paid' and b.payment_status in ('success','completed')),0)
		 - coalesce((select sum(r.amount_fcfa) from public.booking_refunds r where r.artisan_id=$1::uuid and r.status='completed'),0)
		 - coalesce((select sum(w.amount_fcfa) from public.artisan_payout_requests w where w.artisan_id=$1::uuid and w.status in ('requested','processing','paid')),0))::bigint as available_fcfa`, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) payouts(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, "select * from public.artisan_payout_requests where artisan_id=$1::uuid order by created_at desc limit 100", p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) requestPayout(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[struct {
		AmountFCFA int    `json:"amount_fcfa"`
		Method     string `json:"method"`
		Name       string `json:"destination_name"`
		Phone      string `json:"destination_phone"`
		Bank       string `json:"destination_bank"`
		Account    string `json:"destination_account"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Check(in.AmountFCFA > 0 && in.AmountFCFA <= 100_000_000, "amount_fcfa", "Montant invalide.")
	v.Check(in.Method == "mobile_money" || in.Method == "bank_account", "method", "mobile_money ou bank_account.")
	v.Len("destination_name", strings.TrimSpace(in.Name), 3, 120)
	v.Len("destination_phone", in.Phone, 0, 30)
	v.Len("destination_bank", in.Bank, 0, 100)
	v.Len("destination_account", in.Account, 0, 60)
	if err := v.Err(); err != nil {
		return err
	}
	var row []byte
	// la fonction SQL vérifie le solde sous verrou de ligne (pas de double retrait concurrent)
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "select * from public.request_artisan_payout($1,$2,$3,$4,$5,$6)",
			in.AmountFCFA, in.Method, in.Name, in.Phone, in.Bank, in.Account)
		return e
	})
	if err != nil {
		return err
	}
	h.Audit.Record(r, "artisan.payout.request", "payout", "", map[string]any{"amount": in.AmountFCFA, "method": in.Method})
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) refunds(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, "select * from public.booking_refunds where artisan_id=$1::uuid order by created_at desc limit 100", p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}
