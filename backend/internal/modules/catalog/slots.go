package catalog

import (
	"net/http"
	"regexp"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

var (
	dateRe = regexp.MustCompile(`^\d{4}-\d{2}-\d{2}$`)
	timeRe = regexp.MustCompile(`^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$`)
)

func today() string {
	loc, err := time.LoadLocation("Africa/Porto-Novo")
	if err != nil {
		loc = time.FixedZone("WAT", 3600)
	}
	return time.Now().In(loc).Format("2006-01-02")
}

func (h *Handlers) agenda(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	q := r.URL.Query()
	start := q.Get("start")
	if start == "" {
		start = today()
	}
	if !dateRe.MatchString(start) {
		return apperr.BadRequest("start doit être au format AAAA-MM-JJ.")
	}
	var exp any
	if v := q.Get("experience_id"); v != "" {
		if !httpx.IsUUID(v) {
			return apperr.BadRequest("experience_id invalide.")
		}
		exp = v
	}
	days := httpx.QueryInt(r, "days", 7, 1, 31)
	rows, err := db.Rows(r.Context(), h.DB.Read(), "select * from public.get_slot_agenda($1::uuid, $2::date, $3, $4::uuid)", id, start, days, exp)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-cache")
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) upcomingSlots(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	start := r.URL.Query().Get("start")
	if start == "" {
		start = today()
	}
	if !dateRe.MatchString(start) {
		return apperr.BadRequest("start doit être au format AAAA-MM-JJ.")
	}
	var exp any
	if v := r.URL.Query().Get("experience_id"); httpx.IsUUID(v) {
		exp = v
	}
	rows, err := db.Rows(r.Context(), h.DB.Read(), "select * from public.get_upcoming_available_slots($1::uuid, $2::date, $3, $4::uuid)",
		id, start, httpx.QueryInt(r, "days", 14, 1, 60), exp)
	if err != nil {
		return err
	}
	w.Header().Set("Cache-Control", "no-cache")
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) mySlots(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, "select * from public.time_slots where artisan_id = $1::uuid order by slot_date nulls last, day_of_week nulls last, start_time", p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

type slotInput struct {
	Title        *string `json:"title"`
	ExperienceID *string `json:"experience_id"`
	StartTime    *string `json:"start_time"`
	EndTime      *string `json:"end_time"`
	SlotDate     *string `json:"slot_date"`
	Recurrence   *string `json:"recurrence"` // once | daily | weekly
	ValidFrom    *string `json:"valid_from"`
	ValidUntil   *string `json:"valid_until"`
	DayOfWeek    *int    `json:"day_of_week"`
	IsActive     *bool   `json:"is_active"`
}

func (s *slotInput) validate(create bool) error {
	v := httpx.NewValidator()
	if create {
		v.Check(s.StartTime != nil && s.EndTime != nil, "start_time", "Heures de début et de fin obligatoires.")
		v.Check(s.Recurrence != nil, "recurrence", "Champ obligatoire.")
	}
	for name, val := range map[string]*string{"start_time": s.StartTime, "end_time": s.EndTime} {
		if val != nil {
			v.Check(timeRe.MatchString(*val), name, "Heure invalide (HH:MM).")
		}
	}
	for name, val := range map[string]*string{"slot_date": s.SlotDate, "valid_from": s.ValidFrom, "valid_until": s.ValidUntil} {
		if val != nil && *val != "" {
			v.Check(dateRe.MatchString(*val), name, "Date invalide (AAAA-MM-JJ).")
		}
	}
	if s.StartTime != nil && s.EndTime != nil && timeRe.MatchString(*s.StartTime) && timeRe.MatchString(*s.EndTime) {
		v.Check(*s.StartTime < *s.EndTime, "end_time", "La fin doit suivre le début.")
	}
	if s.Recurrence != nil {
		v.Check(*s.Recurrence == "once" || *s.Recurrence == "daily" || *s.Recurrence == "weekly", "recurrence", "once, daily ou weekly.")
		if *s.Recurrence == "once" && create {
			v.Check(s.SlotDate != nil && *s.SlotDate != "", "slot_date", "Date obligatoire pour un créneau unique.")
		}
		if *s.Recurrence == "weekly" && create {
			v.Check(s.DayOfWeek != nil, "day_of_week", "Jour de la semaine obligatoire.")
		}
	}
	if s.DayOfWeek != nil {
		v.Check(*s.DayOfWeek >= 0 && *s.DayOfWeek <= 6, "day_of_week", "0 (dimanche) à 6.")
	}
	if s.ExperienceID != nil && *s.ExperienceID != "" {
		v.UUID("experience_id", *s.ExperienceID)
	}
	if s.Title != nil {
		v.Len("title", *s.Title, 0, 80)
	}
	return v.Err()
}

func nilIfEmpty(s *string) any {
	if s == nil || *s == "" {
		return nil
	}
	return *s
}

func (h *Handlers) createSlot(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	if !p.IsArtisan && !p.IsAdmin {
		return apperr.Forbidden("Réservé aux artisans.")
	}
	in, err := kit.Decode[slotInput](r)
	if err != nil {
		return err
	}
	if err := in.validate(true); err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		if in.ExperienceID != nil && *in.ExperienceID != "" {
			ok, e := db.Exists(r.Context(), tx, "select 1 from public.experiences where id=$1::uuid and guide_id=$2::uuid", *in.ExperienceID, p.UserID)
			if e != nil {
				return e
			}
			if !ok {
				return apperr.Forbidden("Cette expérience ne t'appartient pas.")
			}
		}
		var e error
		row, e = db.Row(r.Context(), tx, `insert into public.time_slots
			(artisan_id, experience_id, title, start_time, end_time, slot_date, recurrence, valid_from, valid_until, day_of_week, is_active)
			values ($1::uuid, $2::uuid, $3, $4::time, $5::time, $6::date, $7, $8::date, $9::date, $10, coalesce($11, true)) returning *`,
			p.UserID, nilIfEmpty(in.ExperienceID), in.Title, *in.StartTime, *in.EndTime, nilIfEmpty(in.SlotDate), *in.Recurrence,
			nilIfEmpty(in.ValidFrom), nilIfEmpty(in.ValidUntil), in.DayOfWeek, in.IsActive)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) updateSlot(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[slotInput](r)
	if err != nil {
		return err
	}
	if err := in.validate(false); err != nil {
		return err
	}
	fields := map[string]any{}
	put := func(k string, v *string) {
		if v != nil {
			fields[k] = nilIfEmpty(v)
		}
	}
	put("title", in.Title)
	put("start_time", in.StartTime)
	put("end_time", in.EndTime)
	put("slot_date", in.SlotDate)
	put("recurrence", in.Recurrence)
	put("valid_from", in.ValidFrom)
	put("valid_until", in.ValidUntil)
	if in.DayOfWeek != nil {
		fields["day_of_week"] = *in.DayOfWeek
	}
	if in.IsActive != nil {
		fields["is_active"] = *in.IsActive
	}
	a := &db.Args{}
	setSQL, err := db.SetClause(fields, map[string]string{"title": "", "start_time": "::time", "end_time": "::time", "slot_date": "::date",
		"recurrence": "", "valid_from": "::date", "valid_until": "::date", "day_of_week": "::int", "is_active": "::bool"}, a)
	if err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "update public.time_slots set "+setSQL+" where id = "+a.Add(id)+"::uuid and artisan_id = "+a.Add(p.UserID)+"::uuid returning *", a.Values()...)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) deleteSlot(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		// un créneau déjà réservé est désactivé plutôt que supprimé
		used, e := db.Exists(r.Context(), tx, "select 1 from public.bookings where time_slot_id=$1::uuid", id)
		if e != nil {
			return e
		}
		var tag interface{ RowsAffected() int64 }
		if used {
			t, e := tx.Exec(r.Context(), "update public.time_slots set is_active=false where id=$1::uuid and artisan_id=$2::uuid", id, p.UserID)
			tag, err = t, e
		} else {
			t, e := tx.Exec(r.Context(), "delete from public.time_slots where id=$1::uuid and artisan_id=$2::uuid", id, p.UserID)
			tag, err = t, e
		}
		if err != nil {
			return err
		}
		n = tag.RowsAffected()
		return nil
	})
	if err != nil {
		return err
	}
	if n == 0 {
		return apperr.NotFound("Créneau introuvable.")
	}
	return httpx.NoContent(w)
}
