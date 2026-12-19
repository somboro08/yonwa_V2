package admin

import (
	"net/http"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

type eventIn struct {
	Title       *string `json:"title"`
	Subtitle    *string `json:"subtitle"`
	Description *string `json:"description"`
	Explanation *string `json:"explanation"`
	PosterURL   *string `json:"poster_url"`
	EventDate   *string `json:"event_date"`
	City        *string `json:"city"`
	IsActive    *bool   `json:"is_active"`
}

func (in *eventIn) fields(create bool) (map[string]any, error) {
	v := httpx.NewValidator()
	f := map[string]any{}
	if create {
		v.Check(in.Title != nil, "title", "Champ obligatoire.")
	}
	text := func(k string, s *string, max int) {
		if s != nil {
			v.Len(k, *s, 0, max)
			f[k] = strings.TrimSpace(*s)
		}
	}
	text("title", in.Title, 160)
	text("subtitle", in.Subtitle, 200)
	text("description", in.Description, 5000)
	text("explanation", in.Explanation, 8000)
	text("city", in.City, 80)
	if in.PosterURL != nil {
		v.Check(*in.PosterURL == "" || strings.HasPrefix(*in.PosterURL, "https://"), "poster_url", "URL https invalide.")
		f["poster_url"] = *in.PosterURL
	}
	if in.EventDate != nil {
		t, e := time.Parse(time.RFC3339, *in.EventDate)
		v.Check(e == nil, "event_date", "Date RFC 3339 attendue.")
		f["event_date"] = t
	}
	if in.IsActive != nil {
		f["is_active"] = *in.IsActive
	}
	return f, v.Err()
}

var eventCols = map[string]string{"title": "", "subtitle": "", "description": "", "explanation": "", "city": "", "poster_url": "", "event_date": "::timestamptz", "is_active": "::bool"}

func (h *Handlers) createEvent(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[eventIn](r)
	if err != nil {
		return err
	}
	f, err := in.fields(true)
	if err != nil {
		return err
	}
	cols, vals := []string{}, []string{}
	a := &db.Args{}
	for k := range f {
		cols = append(cols, k)
		vals = append(vals, a.Add(f[k])+eventCols[k])
	}
	row, err := db.Row(r.Context(), h.DB.Service(), "insert into public.events("+strings.Join(cols, ",")+") values ("+strings.Join(vals, ",")+") returning *", a.Values()...)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.event.create", "event", "", nil)
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) updateEvent(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[eventIn](r)
	if err != nil {
		return err
	}
	f, err := in.fields(false)
	if err != nil {
		return err
	}
	a := &db.Args{}
	set, err := db.SetClause(f, eventCols, a)
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), "update public.events set "+set+" where id="+a.Add(id)+"::uuid returning *", a.Values()...)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.event.update", "event", id, nil)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) deleteEvent(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	tag, err := h.DB.Service().Exec(r.Context(), "delete from public.events where id=$1::uuid", id)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return apperr.NotFound("Événement introuvable.")
	}
	h.Audit.Record(r, "admin.event.delete", "event", id, nil)
	return httpx.NoContent(w)
}

func (h *Handlers) addEventMedia(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		MediaURL   string `json:"media_url"`
		MediaType  string `json:"media_type"`
		Title      string `json:"title"`
		Year       *int   `json:"year"`
		OrderIndex int    `json:"order_index"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Check(strings.HasPrefix(in.MediaURL, "https://") && len(in.MediaURL) <= 1500, "media_url", "URL https invalide.")
	v.Check(in.MediaType == "image" || in.MediaType == "video", "media_type", "image ou video.")
	v.Len("title", in.Title, 0, 200)
	if err := v.Err(); err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), `insert into public.event_media(event_id, media_url, media_type, title, year, order_index)
		values ($1::uuid,$2,$3,nullif($4,''),$5,$6) returning *`, id, in.MediaURL, in.MediaType, in.Title, in.Year, in.OrderIndex)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) deleteEventMedia(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if _, err := h.DB.Service().Exec(r.Context(), "delete from public.event_media where id=$1::uuid", id); err != nil {
		return err
	}
	return httpx.NoContent(w)
}

// --- carrousel ---

type slideIn struct {
	ImageURL  *string `json:"image_url"`
	Title     *string `json:"title"`
	Subtitle  *string `json:"subtitle"`
	Tag       *string `json:"tag"`
	SortOrder *int    `json:"sort_order"`
	IsActive  *bool   `json:"is_active"`
}

func (in *slideIn) fields(create bool) (map[string]any, error) {
	v := httpx.NewValidator()
	f := map[string]any{}
	if create {
		v.Check(in.ImageURL != nil, "image_url", "Champ obligatoire.")
	}
	if in.ImageURL != nil {
		v.Check(strings.HasPrefix(*in.ImageURL, "https://") && len(*in.ImageURL) <= 1500, "image_url", "URL https invalide.")
		f["image_url"] = *in.ImageURL
	}
	for k, s := range map[string]*string{"title": in.Title, "subtitle": in.Subtitle, "tag": in.Tag} {
		if s != nil {
			v.Len(k, *s, 0, 200)
			f[k] = strings.TrimSpace(*s)
		}
	}
	if in.SortOrder != nil {
		f["sort_order"] = *in.SortOrder
	}
	if in.IsActive != nil {
		f["is_active"] = *in.IsActive
	}
	return f, v.Err()
}

var slideCols = map[string]string{"image_url": "", "title": "", "subtitle": "", "tag": "", "sort_order": "::int", "is_active": "::bool"}

func (h *Handlers) carouselList(w http.ResponseWriter, r *http.Request) error {
	rows, err := db.Rows(r.Context(), h.DB.Service(), "select * from public.carousel_slides order by sort_order, created_at")
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) carouselCreate(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[slideIn](r)
	if err != nil {
		return err
	}
	f, err := in.fields(true)
	if err != nil {
		return err
	}
	cols, vals := []string{}, []string{}
	a := &db.Args{}
	for k := range f {
		cols = append(cols, k)
		vals = append(vals, a.Add(f[k])+slideCols[k])
	}
	row, err := db.Row(r.Context(), h.DB.Service(), "insert into public.carousel_slides("+strings.Join(cols, ",")+") values ("+strings.Join(vals, ",")+") returning *", a.Values()...)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.carousel.create", "carousel", "", nil)
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) carouselUpdate(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[slideIn](r)
	if err != nil {
		return err
	}
	f, err := in.fields(false)
	if err != nil {
		return err
	}
	a := &db.Args{}
	set, err := db.SetClause(f, slideCols, a)
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), "update public.carousel_slides set "+set+" where id="+a.Add(id)+"::uuid returning *", a.Values()...)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.carousel.update", "carousel", id, nil)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) carouselDelete(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if _, err := h.DB.Service().Exec(r.Context(), "delete from public.carousel_slides where id=$1::uuid", id); err != nil {
		return err
	}
	h.Audit.Record(r, "admin.carousel.delete", "carousel", id, nil)
	return httpx.NoContent(w)
}

// --- coupons et cartes à gratter ---

func (h *Handlers) coupons(w http.ResponseWriter, r *http.Request) error {
	rows, err := db.Rows(r.Context(), h.DB.Service(), "select * from public.coupons order by created_at desc limit 200")
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) createCoupon(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[struct {
		Code          string  `json:"code"`
		DiscountType  string  `json:"discount_type"`
		DiscountValue float64 `json:"discount_value"`
		MaxUses       int     `json:"max_uses"`
		ExpiresAt     *string `json:"expires_at"`
	}](r)
	if err != nil {
		return err
	}
	in.Code = strings.ToUpper(strings.TrimSpace(in.Code))
	v := httpx.NewValidator()
	v.Len("code", in.Code, 3, 40)
	v.Check(in.DiscountType == "PERCENT" || in.DiscountType == "FIXED", "discount_type", "PERCENT ou FIXED.")
	v.Check(in.DiscountValue > 0 && (in.DiscountType != "PERCENT" || in.DiscountValue <= 100), "discount_value", "Valeur invalide.")
	v.Check(in.MaxUses >= 1 && in.MaxUses <= 1_000_000, "max_uses", "Utilisations maximum invalides.")
	var exp any
	if in.ExpiresAt != nil && *in.ExpiresAt != "" {
		t, e := time.Parse(time.RFC3339, *in.ExpiresAt)
		v.Check(e == nil, "expires_at", "Date RFC 3339 attendue.")
		exp = t
	}
	if err := v.Err(); err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), `insert into public.coupons(code, discount_type, discount_value, max_uses, current_uses, expires_at)
		values ($1,$2,$3,$4,0,$5) returning *`, in.Code, in.DiscountType, in.DiscountValue, in.MaxUses, exp)
	if err != nil {
		return err
	}
	h.Audit.Record(r, "admin.coupon.create", "coupon", "", map[string]any{"code": in.Code})
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) deleteCoupon(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if _, err := h.DB.Service().Exec(r.Context(), "delete from public.coupons where id=$1::uuid", id); err != nil {
		return err
	}
	h.Audit.Record(r, "admin.coupon.delete", "coupon", id, nil)
	return httpx.NoContent(w)
}

func (h *Handlers) grantScratchCard(w http.ResponseWriter, r *http.Request) error {
	in, err := kit.Decode[struct {
		UserID     string `json:"user_id"`
		ExpiresInD int    `json:"expires_in_days"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.UUID("user_id", in.UserID)
	if in.ExpiresInD == 0 {
		in.ExpiresInD = 30
	}
	v.Check(in.ExpiresInD >= 1 && in.ExpiresInD <= 365, "expires_in_days", "Entre 1 et 365 jours.")
	if err := v.Err(); err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Service(), `insert into public.scratch_cards(user_id, status, expires_at)
		values ($1::uuid,'UNSCRATCHED', now() + make_interval(days => $2)) returning *`, in.UserID, in.ExpiresInD)
	if err != nil {
		return err
	}
	h.Notify(r.Context(), in.UserID, "scratch_card", "Une carte à gratter t'attend 🎁", "Découvre ta récompense dans ton espace cadeaux.", nil)
	h.Audit.Record(r, "admin.scratch.grant", "scratch_card", "", map[string]any{"user_id": in.UserID})
	return httpx.Raw(w, http.StatusCreated, row)
}
