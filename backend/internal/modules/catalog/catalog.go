// Package catalog : expériences, avis, favoris, créneaux, annuaire d'artisans, carrousel.
package catalog

import (
	"context"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

type Handlers struct{ *kit.Deps }

var ruleWrite = ratelimit.Rule{Name: "catalog_write", Limit: 60, Window: time.Minute}

func (h *Handlers) Routes(r *httpx.Router) {
	opt, authed := h.OptionalAuth(), h.Authed()
	w := h.Limit(ruleWrite)

	r.GET("/experiences", h.list, opt)
	r.GET("/experiences/mine", h.mine, authed)
	r.GET("/experiences/{id}", h.get, opt)
	r.POST("/experiences", h.create, authed, w)
	r.PATCH("/experiences/{id}", h.update, authed, w)
	r.DELETE("/experiences/{id}", h.deactivate, authed, w)
	r.GET("/experiences/{id}/reviews", h.reviews)
	r.POST("/experiences/{id}/reviews", h.review, authed, w)

	r.GET("/favorites", h.favorites, authed)
	r.PUT("/favorites/{experience_id}", h.addFavorite, authed, w)
	r.DELETE("/favorites/{experience_id}", h.removeFavorite, authed, w)

	r.GET("/artisans", h.artisans)
	r.GET("/artisans/{id}/agenda", h.agenda)
	r.GET("/artisans/{id}/slots", h.upcomingSlots)
	r.GET("/slots", h.mySlots, authed)
	r.POST("/slots", h.createSlot, authed, w)
	r.PATCH("/slots/{id}", h.updateSlot, authed, w)
	r.DELETE("/slots/{id}", h.deleteSlot, authed, w)

	r.GET("/carousel", h.carousel)
	r.GET("/profiles/{id}", h.profile)
	r.PATCH("/profiles/me", h.updateProfile, authed, w)
}

const expCols = `e.id, e.title, e.tagline, e.description, e.city, e.category, e.guide_name, e.guide_id, e.images, e.videos,
	e.rating, e.review_count, e.duration, e.group_size, e.price_fcfa, e.latitude, e.longitude, e.is_active, e.created_at, e.allow_download`

func (h *Handlers) list(w http.ResponseWriter, r *http.Request) error {
	q := r.URL.Query()
	a := &db.Args{}
	where := []string{"e.is_active"}
	if v := q.Get("city"); v != "" {
		where = append(where, "lower(e.city) = lower("+a.Add(v)+")")
	}
	if v := q.Get("category"); v != "" {
		where = append(where, "lower(e.category) = lower("+a.Add(v)+")")
	}
	if v := q.Get("guide_id"); v != "" {
		if !httpx.IsUUID(v) {
			return apperr.BadRequest("guide_id invalide.")
		}
		where = append(where, "e.guide_id = "+a.Add(strings.ToLower(v))+"::uuid")
	}
	if v := q.Get("q"); v != "" {
		if len(v) > 100 {
			v = v[:100]
		}
		esc := strings.NewReplacer(`\`, `\\`, `%`, `\%`, `_`, `\_`).Replace(strings.ToLower(v))
		where = append(where, "(lower(e.title) like '%'||"+a.Add(esc)+"||'%' or lower(coalesce(e.tagline,'')) like '%'||"+a.Add(esc)+"||'%' or lower(e.city) like '%'||"+a.Add(esc)+"||'%')")
	}
	if n := httpx.QueryInt(r, "min_price", -1, -1, 100_000_000); n >= 0 {
		where = append(where, "e.price_fcfa >= "+a.Add(n))
	}
	if n := httpx.QueryInt(r, "max_price", -1, -1, 100_000_000); n >= 0 {
		where = append(where, "e.price_fcfa <= "+a.Add(n))
	}
	order := map[string]string{"price_asc": "e.price_fcfa asc", "price_desc": "e.price_fcfa desc", "rating": "e.rating desc nulls last"}[q.Get("sort")]
	if order == "" {
		order = "e.created_at desc"
	}
	limit, offset := httpx.Page(r, 20, 100)
	rows, err := db.Rows(r.Context(), h.DB.Read(), "select "+expCols+" from public.experiences e where "+strings.Join(where, " and ")+
		" order by "+order+", e.id limit "+a.Add(limit)+" offset "+a.Add(offset), a.Values()...)
	if err != nil {
		return err
	}
	kit.Public(w, 30)
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) get(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	// Actif pour tout le monde ; une expérience désactivée reste lisible par son auteur et les admins (via RLS).
	if p := httpx.PrincipalFrom(r.Context()); p != nil {
		var row []byte
		err = h.DB.AsUser(r.Context(), p.UserID, func(tx db.Q) error {
			var e error
			row, e = db.Row(r.Context(), tx, "select "+expCols+" from public.experiences e where e.id = $1::uuid", id)
			return e
		})
		if err != nil {
			return err
		}
		return httpx.Raw(w, http.StatusOK, row)
	}
	row, err := db.Row(r.Context(), h.DB.Read(), "select "+expCols+" from public.experiences e where e.id = $1::uuid and e.is_active", id)
	if err != nil {
		return err
	}
	kit.Public(w, 30)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) mine(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, "select "+expCols+" from public.experiences e where e.guide_id = $1::uuid order by e.created_at desc", p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

type expInput struct {
	Title         *string   `json:"title"`
	Tagline       *string   `json:"tagline"`
	Description   *string   `json:"description"`
	City          *string   `json:"city"`
	Category      *string   `json:"category"`
	Duration      *string   `json:"duration"`
	GroupSize     *string   `json:"group_size"`
	PriceFCFA     *int      `json:"price_fcfa"`
	Latitude      *float64  `json:"latitude"`
	Longitude     *float64  `json:"longitude"`
	Images        *[]string `json:"images"`
	Videos        *[]string `json:"videos"`
	IsActive      *bool     `json:"is_active"`
	AllowDownload *bool     `json:"allow_download"`
	GuideID       *string   `json:"guide_id"` // admin uniquement
}

func validURLs(field string, list *[]string, max int, v *httpx.Validator) {
	if list == nil {
		return
	}
	v.Check(len(*list) <= max, field, "Trop d'éléments.")
	for _, s := range *list {
		u, err := url.Parse(s)
		v.Check(err == nil && u.Scheme == "https" && u.Host != "" && len(s) <= 1000, field, "URL https invalide.")
	}
}

func (in *expInput) validate(create bool) error {
	v := httpx.NewValidator()
	if create {
		v.Check(in.Title != nil, "title", "Champ obligatoire.")
		v.Check(in.City != nil, "city", "Champ obligatoire.")
		v.Check(in.PriceFCFA != nil, "price_fcfa", "Champ obligatoire.")
	}
	if in.Title != nil {
		v.Len("title", *in.Title, 3, 120)
	}
	if in.City != nil {
		v.Len("city", *in.City, 2, 80)
	}
	if in.Tagline != nil {
		v.Len("tagline", *in.Tagline, 0, 200)
	}
	if in.Description != nil {
		v.Len("description", *in.Description, 0, 5000)
	}
	if in.Category != nil {
		v.Len("category", *in.Category, 2, 40)
	}
	if in.PriceFCFA != nil {
		v.Check(*in.PriceFCFA >= 0 && *in.PriceFCFA <= 10_000_000, "price_fcfa", "Prix invalide.")
	}
	if in.Latitude != nil {
		v.Check(*in.Latitude >= -90 && *in.Latitude <= 90, "latitude", "Latitude invalide.")
	}
	if in.Longitude != nil {
		v.Check(*in.Longitude >= -180 && *in.Longitude <= 180, "longitude", "Longitude invalide.")
	}
	validURLs("images", in.Images, 12, v)
	validURLs("videos", in.Videos, 6, v)
	return v.Err()
}

func (h *Handlers) create(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	if !p.IsArtisan && !p.IsAdmin {
		return apperr.Forbidden("Seuls les artisans validés peuvent créer une expérience.")
	}
	in, err := kit.Decode[expInput](r)
	if err != nil {
		return err
	}
	if err := in.validate(true); err != nil {
		return err
	}
	guide := p.UserID
	if in.GuideID != nil && p.IsAdmin && httpx.IsUUID(*in.GuideID) {
		guide = strings.ToLower(*in.GuideID)
	}
	images, videos := []string{}, []string{}
	if in.Images != nil {
		images = *in.Images
	}
	if in.Videos != nil {
		videos = *in.Videos
	}
	category := "culture"
	if in.Category != nil {
		category = strings.ToLower(strings.TrimSpace(*in.Category))
	}
	allow := true
	if in.AllowDownload != nil {
		allow = *in.AllowDownload
	}
	var row []byte
	err = h.DB.AsUser(r.Context(), p.UserID, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, `insert into public.experiences
			(title, tagline, description, city, category, guide_name, guide_id, images, videos, duration, group_size, price_fcfa, latitude, longitude, allow_download)
			values (trim($1), $2, $3, trim($4), $5, (select display_name from public.profiles where id = $6::uuid), $6::uuid,
			        $7::text[], $8::text[], $9, $10, $11, $12, $13, $14) returning *`,
			*in.Title, in.Tagline, in.Description, *in.City, category, guide, images, videos, in.Duration, in.GroupSize,
			*in.PriceFCFA, in.Latitude, in.Longitude, allow)
		return e
	})
	if err != nil {
		return err
	}
	h.Audit.Record(r, "experience.create", "experience", "", nil)
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) update(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[expInput](r)
	if err != nil {
		return err
	}
	if err := in.validate(false); err != nil {
		return err
	}
	fields := map[string]any{}
	set := func(k string, v any, ok bool) {
		if ok {
			fields[k] = v
		}
	}
	set("title", deref(in.Title), in.Title != nil)
	set("tagline", deref(in.Tagline), in.Tagline != nil)
	set("description", deref(in.Description), in.Description != nil)
	set("city", deref(in.City), in.City != nil)
	set("category", strings.ToLower(deref(in.Category)), in.Category != nil)
	set("duration", deref(in.Duration), in.Duration != nil)
	set("group_size", deref(in.GroupSize), in.GroupSize != nil)
	set("price_fcfa", derefInt(in.PriceFCFA), in.PriceFCFA != nil)
	set("latitude", in.Latitude, in.Latitude != nil)
	set("longitude", in.Longitude, in.Longitude != nil)
	if in.Images != nil {
		fields["images"] = *in.Images
	}
	if in.Videos != nil {
		fields["videos"] = *in.Videos
	}
	set("is_active", derefBool(in.IsActive), in.IsActive != nil)
	set("allow_download", derefBool(in.AllowDownload), in.AllowDownload != nil)
	a := &db.Args{}
	setSQL, err := db.SetClause(fields, map[string]string{
		"title": "", "tagline": "", "description": "", "city": "", "category": "", "duration": "", "group_size": "",
		"price_fcfa": "::int", "latitude": "::float8", "longitude": "::float8", "images": "::text[]", "videos": "::text[]",
		"is_active": "::bool", "allow_download": "::bool"}, a)
	if err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "update public.experiences set "+setSQL+" where id = "+a.Add(id)+"::uuid returning *", a.Values()...)
		return e
	})
	if err != nil {
		return err // RLS : 404 si l'expérience n'appartient pas à l'appelant
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}
func derefInt(i *int) int {
	if i == nil {
		return 0
	}
	return *i
}
func derefBool(b *bool) bool { return b != nil && *b }

// deactivate : on ne supprime pas (réservations existantes) : l'expérience est désactivée.
func (h *Handlers) deactivate(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), "update public.experiences set is_active = false where id = $1::uuid", id)
		n = tag.RowsAffected()
		return e
	})
	if err != nil {
		return err
	}
	if n == 0 {
		return apperr.NotFound("Expérience introuvable.")
	}
	h.Audit.Record(r, "experience.deactivate", "experience", id, nil)
	return httpx.NoContent(w)
}

func (h *Handlers) reviews(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	limit, offset := httpx.Page(r, 20, 100)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select rv.id, rv.rating, rv.comment, rv.created_at, rv.user_id,
		p.display_name, p.avatar_url from public.reviews rv left join public.profiles p on p.id = rv.user_id
		where rv.experience_id = $1::uuid order by rv.created_at desc limit $2 offset $3`, id, limit, offset)
	if err != nil {
		return err
	}
	kit.Public(w, 15)
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) review(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		Rating  int    `json:"rating"`
		Comment string `json:"comment"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	v.Check(in.Rating >= 1 && in.Rating <= 5, "rating", "Note entre 1 et 5.")
	v.Len("comment", in.Comment, 0, 1500)
	if err := v.Err(); err != nil {
		return err
	}
	ok, err := db.Exists(r.Context(), h.DB.Service(), `select 1 from public.bookings
		where user_id = $1::uuid and experience_id = $2::uuid and status = 'paid'`, p.UserID, id)
	if err != nil {
		return err
	}
	if !ok {
		return apperr.Forbidden("Tu peux noter une expérience après l'avoir réservée et réglée.")
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = upsertReview(r.Context(), tx, p.UserID, id, in.Rating, strings.TrimSpace(in.Comment))
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func upsertReview(ctx context.Context, tx db.Q, userID, expID string, rating int, comment string) ([]byte, error) {
	tag, err := tx.Exec(ctx, "update public.reviews set rating=$3, comment=$4 where user_id=$1::uuid and experience_id=$2::uuid", userID, expID, rating, comment)
	if err != nil {
		return nil, err
	}
	if tag.RowsAffected() > 0 {
		return db.Row(ctx, tx, "select * from public.reviews where user_id=$1::uuid and experience_id=$2::uuid limit 1", userID, expID)
	}
	return db.Row(ctx, tx, "insert into public.reviews(experience_id, user_id, rating, comment) values ($1::uuid,$2::uuid,$3,$4) returning *", expID, userID, rating, comment)
}

func (h *Handlers) favorites(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	rows, err := h.UserRows(r, `select f.id, f.experience_id, f.created_at, to_jsonb(e) - 'guide_id' as experience
		from public.favorites f join public.experiences e on e.id = f.experience_id
		where f.user_id = $1::uuid and e.is_active order by f.created_at desc`, p.UserID)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) addFavorite(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "experience_id")
	if err != nil {
		return err
	}
	err = h.UserTx(r, func(tx db.Q) error {
		_, e := tx.Exec(r.Context(), `insert into public.favorites(user_id, experience_id)
			select $1::uuid, $2::uuid where not exists (select 1 from public.favorites where user_id=$1::uuid and experience_id=$2::uuid)`, p.UserID, id)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) removeFavorite(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "experience_id")
	if err != nil {
		return err
	}
	err = h.UserTx(r, func(tx db.Q) error {
		_, e := tx.Exec(r.Context(), "delete from public.favorites where user_id=$1::uuid and experience_id=$2::uuid", p.UserID, id)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) artisans(w http.ResponseWriter, r *http.Request) error {
	limit, offset := httpx.Page(r, 50, 200)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select p.id, p.display_name, p.avatar_url, p.bio,
		(select count(*) from public.experiences e where e.guide_id = p.id and e.is_active) as experience_count
		from public.profiles p where p.is_artisan order by p.display_name limit $1 offset $2`, limit, offset)
	if err != nil {
		return err
	}
	kit.Public(w, 60)
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) profile(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Read(), "select id, display_name, avatar_url, bio, is_artisan from public.profiles where id = $1::uuid", id)
	if err != nil {
		return err
	}
	kit.Public(w, 60)
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) updateProfile(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[struct {
		DisplayName *string `json:"display_name"`
		Phone       *string `json:"phone"`
		Bio         *string `json:"bio"`
		AvatarURL   *string `json:"avatar_url"`
	}](r)
	if err != nil {
		return err
	}
	v := httpx.NewValidator()
	if in.DisplayName != nil {
		v.Len("display_name", *in.DisplayName, 2, 80)
	}
	if in.Phone != nil {
		v.Len("phone", *in.Phone, 0, 30)
	}
	if in.Bio != nil {
		v.Len("bio", *in.Bio, 0, 600)
	}
	if in.AvatarURL != nil && *in.AvatarURL != "" {
		// l'avatar doit pointer vers le bucket public de l'utilisateur
		prefix := h.Storage.PublicURL("avatars", p.UserID+"/")
		v.Check(prefix != "" && strings.HasPrefix(*in.AvatarURL, prefix), "avatar_url", "Avatar invalide : envoie d'abord le fichier via /v1/storage/avatars/upload.")
	}
	if err := v.Err(); err != nil {
		return err
	}
	fields := map[string]any{}
	if in.DisplayName != nil {
		fields["display_name"] = strings.TrimSpace(*in.DisplayName)
	}
	if in.Phone != nil {
		fields["phone"] = strings.TrimSpace(*in.Phone)
	}
	if in.Bio != nil {
		fields["bio"] = strings.TrimSpace(*in.Bio)
	}
	if in.AvatarURL != nil {
		fields["avatar_url"] = *in.AvatarURL
	}
	a := &db.Args{}
	setSQL, err := db.SetClause(fields, map[string]string{"display_name": "", "phone": "", "bio": "", "avatar_url": ""}, a)
	if err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "update public.profiles set "+setSQL+" where id = "+a.Add(p.UserID)+"::uuid returning id, display_name, email, avatar_url, phone, bio, is_artisan, is_admin", a.Values()...)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) carousel(w http.ResponseWriter, r *http.Request) error {
	rows, err := db.Rows(r.Context(), h.DB.Read(), "select id, image_url, title, subtitle, tag, sort_order from public.carousel_slides where is_active order by sort_order, created_at")
	if err != nil {
		return err
	}
	kit.Public(w, 60)
	return httpx.Raw(w, http.StatusOK, rows)
}
