package content

import (
	"net/http"
	"strings"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/kit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

func (h *Handlers) events(w http.ResponseWriter, r *http.Request) error {
	limit, offset := httpx.Page(r, 20, 50)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select e.*, (select count(*) from public.event_likes l where l.event_id=e.id) as like_count,
		(select count(*) from public.event_comments c where c.event_id=e.id) as comment_count
		from public.events e where e.is_active order by e.event_date desc nulls last limit $1 offset $2`, limit, offset)
	if err != nil {
		return err
	}
	kit.Public(w, 30)
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) event(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	row, err := db.Row(r.Context(), h.DB.Read(), `select e.*, (select count(*) from public.event_likes l where l.event_id=e.id) as like_count,
		(select count(*) from public.event_comments c where c.event_id=e.id) as comment_count,
		($2::uuid is not null and exists (select 1 from public.event_likes l where l.event_id=e.id and l.media_id is null and l.user_id=$2::uuid)) as liked,
		($2::uuid is not null and exists (select 1 from public.event_favorites f where f.event_id=e.id and f.user_id=$2::uuid)) as favorited
		from public.events e where e.id=$1::uuid and e.is_active`, id, uidOf(r))
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, row)
}

func (h *Handlers) eventMedia(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	rows, err := db.Rows(r.Context(), h.DB.Read(), "select * from public.event_media where event_id=$1::uuid order by order_index, year nulls last, created_at", id)
	if err != nil {
		return err
	}
	kit.Public(w, 60)
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) eventComments(w http.ResponseWriter, r *http.Request) error {
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	limit, offset := httpx.Page(r, 30, 100)
	rows, err := db.Rows(r.Context(), h.DB.Read(), `select c.id, c.event_id, c.content, c.created_at, c.user_id, p.display_name, p.avatar_url
		from public.event_comments c left join public.profiles p on p.id=c.user_id
		where c.event_id=$1::uuid order by c.created_at desc limit $2 offset $3`, id, limit, offset)
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusOK, rows)
}

func (h *Handlers) eventComment(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	in, err := kit.Decode[struct {
		Content string `json:"content"`
	}](r)
	if err != nil {
		return err
	}
	in.Content = strings.TrimSpace(in.Content)
	v := httpx.NewValidator()
	v.Len("content", in.Content, 1, 1000)
	if err := v.Err(); err != nil {
		return err
	}
	var row []byte
	err = h.UserTx(r, func(tx db.Q) error {
		var e error
		row, e = db.Row(r.Context(), tx, `insert into public.event_comments(event_id, user_id, content)
			select e.id, $2::uuid, $3 from public.events e where e.id=$1::uuid and e.is_active returning *`, id, p.UserID, in.Content)
		return e
	})
	if err != nil {
		return err
	}
	return httpx.Raw(w, http.StatusCreated, row)
}

func (h *Handlers) eventCommentDelete(w http.ResponseWriter, r *http.Request) error {
	p, _ := httpx.MustPrincipal(r)
	id, err := httpx.PathUUID(r, "id")
	if err != nil {
		return err
	}
	var n int64
	err = h.UserTx(r, func(tx db.Q) error {
		tag, e := tx.Exec(r.Context(), "delete from public.event_comments where id=$1::uuid and (user_id=$2::uuid or $3)", id, p.UserID, p.IsAdmin)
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

// eventToggle : like ou favori d'un événement (clé : utilisateur + événement, hors médias).
func (h *Handlers) eventToggle(table string, add bool) httpx.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) error {
		p, _ := httpx.MustPrincipal(r)
		id, err := httpx.PathUUID(r, "id")
		if err != nil {
			return err
		}
		extra := ""
		if table == "event_likes" {
			extra = " and media_id is null"
		}
		err = h.UserTx(r, func(tx db.Q) error {
			var e error
			if add {
				_, e = tx.Exec(r.Context(), "insert into public."+table+"(event_id, user_id) select $1::uuid, $2::uuid where not exists (select 1 from public."+table+" where event_id=$1::uuid and user_id=$2::uuid"+extra+")", id, p.UserID)
			} else {
				_, e = tx.Exec(r.Context(), "delete from public."+table+" where event_id=$1::uuid and user_id=$2::uuid"+extra, id, p.UserID)
			}
			return e
		})
		if err != nil {
			return err
		}
		return httpx.NoContent(w)
	}
}
