// Package kit regroupe les dépendances et helpers communs aux modules métier.
package kit

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"

	"github.com/somboro08/yonwa_v2/backend/internal/modules/auth"
	"github.com/somboro08/yonwa_v2/backend/internal/modules/storage"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/audit"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/ratelimit"
)

// Deps : tout ce dont un module métier a besoin.
type Deps struct {
	DB      *db.DB
	Guard   *auth.Guard
	Limiter ratelimit.Limiter
	IP      *httpx.ClientIP
	Audit   *audit.Logger
	Storage *storage.Manager
	Idem    httpx.Middleware
	Log     *slog.Logger
}

func (d *Deps) Authed() httpx.Middleware       { return d.Guard.Authenticate(false) }
func (d *Deps) OptionalAuth() httpx.Middleware { return d.Guard.Authenticate(true) }

// Limit applique une règle par utilisateur (repli IP).
func (d *Deps) Limit(rule ratelimit.Rule) httpx.Middleware {
	return httpx.RateLimit(d.Limiter, rule, httpx.ByUser(d.IP))
}

// UserRows exécute un SELECT avec l'identité de l'appelant : les politiques RLS s'appliquent.
func (d *Deps) UserRows(r *http.Request, sql string, args ...any) (json.RawMessage, error) {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return nil, err
	}
	var out json.RawMessage
	err = d.DB.AsUser(r.Context(), p.UserID, func(tx db.Q) error {
		var e error
		out, e = db.Rows(r.Context(), tx, sql, args...)
		return e
	})
	return out, err
}

// UserRow : comme UserRows pour une seule ligne (404 si absente).
func (d *Deps) UserRow(r *http.Request, sql string, args ...any) (json.RawMessage, error) {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return nil, err
	}
	var out json.RawMessage
	err = d.DB.AsUser(r.Context(), p.UserID, func(tx db.Q) error {
		var e error
		out, e = db.Row(r.Context(), tx, sql, args...)
		return e
	})
	return out, err
}

// UserTx exécute fn dans une transaction avec l'identité de l'appelant.
func (d *Deps) UserTx(r *http.Request, fn func(tx db.Q) error) error {
	p, err := httpx.MustPrincipal(r)
	if err != nil {
		return err
	}
	return d.DB.AsUser(r.Context(), p.UserID, fn)
}

// Notify crée une notification pour un utilisateur (meilleur effort).
func (d *Deps) Notify(ctx context.Context, userID, typ, title, body string, data map[string]any) {
	if data == nil {
		data = map[string]any{}
	}
	b, _ := json.Marshal(data)
	_, err := d.DB.Service().Exec(context.WithoutCancel(ctx), `insert into public.notifications(user_id, type, title, body, data)
		values ($1::uuid, $2, $3, $4, $5::jsonb)`, userID, typ, title, body, string(b))
	if err != nil {
		d.Log.Warn("notification non créée", "type", typ, "err", err)
	}
}

// Decode lit un corps JSON typé.
func Decode[T any](r *http.Request) (T, error) {
	var v T
	err := httpx.DecodeJSON(r, &v)
	return v, err
}

// Public marque une réponse comme cacheable brièvement (catalogue public).
func Public(w http.ResponseWriter, seconds int) {
	w.Header().Set("Cache-Control", "public, max-age="+itoa(seconds))
}

func itoa(n int) string {
	if n == 0 {
		return "0"
	}
	var b [12]byte
	i := len(b)
	for n > 0 {
		i--
		b[i] = byte('0' + n%10)
		n /= 10
	}
	return string(b[i:])
}
