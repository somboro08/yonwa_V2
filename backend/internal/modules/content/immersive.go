package content

import (
	"crypto/rand"
	"encoding/binary"
	"net/http"
	"net/url"
	"strings"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

func randInt(n int) int {
	var b [8]byte
	_, _ = rand.Read(b[:])
	return int(binary.BigEndian.Uint64(b[:]) % uint64(n))
}

func uidOf(r *http.Request) any {
	if p := httpx.PrincipalFrom(r.Context()); p != nil {
		return p.UserID
	}
	return nil
}

const immersiveSelect = `select c.*, pr.display_name as artisan_name, pr.avatar_url as artisan_avatar,
	($1::uuid is not null and exists (select 1 from public.immersive_content_reactions x where x.content_id=c.id and x.user_id=$1::uuid)) as reacted,
	($1::uuid is not null and exists (select 1 from public.immersive_content_saves x where x.content_id=c.id and x.user_id=$1::uuid)) as saved
	from public.immersive_contents c left join public.profiles pr on pr.id = c.artisan_id`

func (h *Handlers) immersiveList(w http.ResponseWriter, r *http.Request) error {
	a := &db.Args{}
	uid := a.Add(uidOf(r)) // $1
	_ = uid
	where := []string{"c.is_active"}
	for _, f := range [][2]string{{"experience_id", "c.experience_id"}, {"artisan_id", "c.artisan_id"}} {
		if v := r.URL.Query().Get(f[0]); v != "" {
			if !httpx.IsUUID(v) {
				return apperr.BadRequest(f[0] + " invalide.")
			}
			where = append(where, f[1]+" = "+a.Add(strings.ToLower(v))+"::uuid")
		}
	}
	limit, offset := httpx.Page(r, 20, 50)
	rows, err := db.Rows(r.Context(), h.DB.Read(), immersiveSelect+" where "+strings.Join(where, " and ")+
		" order by c.created_at desc limit "+a.Add(limit)+" offset "+a.Add(offset), a.Values()...)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) immersiveGet(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Read(), immersiveSelect+" where c.id=$2::uuid and c.is_active", uidOf(r), id)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) immersiveSaved(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	limit, offset := httpx.Page(r, 20, 50)
	rows, err := db.Rows(r.Context(), h.DB.Read(), immersiveSelect+` join public.immersive_content_saves s on s.content_id=c.id and s.user_id=$1::uuid
		where c.is_active order by s.created_at desc limit $2 offset $3`, p.UserID, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

type immersiveIn struct {
	ExperienceID    *string `json:"experience_id"`
	Title           *string `json:"title"`
	Description     *string `json:"description"`
	MediaURL        *string `json:"media_url"`
	MediaType       *string `json:"media_type"`
	ThumbnailURL    *string `json:"thumbnail_url"`
	DurationSeconds *int    `json:"duration_seconds"`
	AllowDownload   *bool   `json:"allow_download"`
	IsActive        *bool   `json:"is_active"`
}

func httpsURL(s string) bool {
	u, err := url.Parse(s)
	return err == nil && u.Scheme == "https" && u.Host != "" && len(s) <= 1500
}

func (in *immersiveIn) validate(create bool) error {
	v := httpx.NewValidator()
	if create {
		v.Check(in.Title != nil && in.MediaURL != nil && in.MediaType != nil, "title", "title, media_url et media_type sont obligatoires.")
	}
	if in.Title != nil {
		v.Len("title", strings.TrimSpace(*in.Title), 2, 120)
	}
	if in.Description != nil {
		v.Len("description", *in.Description, 0, 2000)
	}
	if in.MediaURL != nil {
		v.Check(httpsURL(*in.MediaURL), "media_url", "URL https invalide.")
	}
	if in.ThumbnailURL != nil && *in.ThumbnailURL != "" {
		v.Check(httpsURL(*in.ThumbnailURL), "thumbnail_url", "URL https invalide.")
	}
	if in.MediaType != nil {
		v.Check(*in.MediaType == "image" || *in.MediaType == "video", "media_type", "image ou video.")
	}
	if in.DurationSeconds != nil {
		v.Check(*in.DurationSeconds >= 0 && *in.DurationSeconds <= 3600, "duration_seconds", "Durée invalide.")
	}
	if in.ExperienceID != nil && *in.ExperienceID != "" {
		v.UUID("experience_id", *in.ExperienceID)
	}
	return v.Err()
}

func nilIfEmpty(s *string) any {
	if s == nil || *s == "" {
		return nil
	}
	return *s
}

func (h *Handlers) immersiveCreate(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	in, err := kit.Decode[immersiveIn](r)
	if err != nil {
		return err
	}
	if err := in.validate(true); err != nil {
		return err
	}
	allow := in.AllowDownload != nil && *in.AllowDownload
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, `insert into public.immersive_contents
			(artisan_id, experience_id, title, description, media_url, media_type, thumbnail_url, duration_seconds, allow_download)
			values ($1::uuid, $2::uuid, trim($3), $4, $5, $6, $7, $8, $9) returning *`,
			p.UserID, nilIfEmpty(in.ExperienceID), *in.Title, in.Description, *in.MediaURL, *in.MediaType, nilIfEmpty(in.ThumbnailURL), in.DurationSeconds, allow)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) immersiveUpdate(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[immersiveIn](r)
	if err != nil {
		return err
	}
	if err := in.validate(false); err != nil {
		return err
	}
	f := map[string]any{}
	if in.Title != nil {
		f["title"] = strings.TrimSpace(*in.Title)
	}
	if in.Description != nil {
		f["description"] = *in.Description
	}
	if in.ThumbnailURL != nil {
		f["thumbnail_url"] = nilIfEmpty(in.ThumbnailURL)
	}
	if in.AllowDownload != nil {
		f["allow_download"] = *in.AllowDownload
	}
	if in.IsActive != nil {
		f["is_active"] = *in.IsActive
	}
	a := &db.Args{}
	set, err := db.SetClause(f, map[string]string{"title": "", "description": "", "thumbnail_url": "", "allow_download": "::bool", "is_active": "::bool"}, a)
	if err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, "update public.immersive_contents set "+set+" where id="+a.Add(id)+"::uuid returning *", a.Values()...)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) immersiveDelete(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), "delete from public.immersive_contents where id=$1::uuid", id)
		n = tag.RowsAffected()
		return e
	})
	if err != nil {
		return err
	}
	if n == 0 {
		return apperr.NotFound("Contenu introuvable.")
	}
	return httpx.NoContent(w)
}

func (h *Handlers) immersiveView(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	if _, err := h.DB.Service().Exec(r.Context(), "select public.increment_immersive_content_view($1::uuid)", id); err != nil {
		return err
	}
	return httpx.NoContent(w)
}

func (h *Handlers) immersiveComments(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	limit, offset := httpx.Page(r, 30, 100)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select c.id, c.content_id, c.parent_id, c.body, c.like_count, c.created_at, c.user_id,
		p.display_name, p.avatar_url,
		($2::uuid is not null and exists (select 1 from public.immersive_comment_likes l where l.comment_id=c.id and l.user_id=$2::uuid)) as liked
		from public.immersive_content_comments c left join public.profiles p on p.id=c.user_id
		where c.content_id=$1::uuid order by c.created_at desc limit $3 offset $4`, id, uidOf(r), limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) immersiveComment(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		Body     string `json:"body"`
		ParentID string `json:"parent_id"`
	}](r)
	if err != nil {
		return err
	}
	in.Body = strings.TrimSpace(in.Body)
	v := httpx.NewValidator()
	v.Len("body", in.Body, 1, 1000)
	if in.ParentID != "" {
		v.UUID("parent_id", in.ParentID)
	}
	if err := v.Err(); err != nil {
		return err
	}
	var parent any
	if in.ParentID != "" {
		parent = in.ParentID
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, `insert into public.immersive_content_comments(content_id, user_id, parent_id, body)
			select $1::uuid, $2::uuid, $3::uuid, $4
			where $3::uuid is null or exists (select 1 from public.immersive_content_comments pc where pc.id=$3::uuid and pc.content_id=$1::uuid)
			returning *`, id, p.UserID, parent, in.Body)
		return e
	})
	if err != nil {
		if apperr.From(err).Status == http.StatusNotFound {
			return apperr.BadRequest("Commentaire parent introuvable.")
		}
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) immersiveCommentDelete(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), "delete from public.immersive_content_comments where id=$1::uuid and (user_id=$2::uuid or $3)", id, p.UserID, p.IsAdmin)
		n = tag.RowsAffected()
		return e
	})
	if err != nil {
		return err
	}
	if n == 0 {
		return apperr.NotFound("Commentaire introuvable.")
	}
	return httpx.NoContent(w)
}
