// Package idempotency rend les POST sensibles (paiement, réservation) sûrs à
// rejouer : un client qui réessaie après une coupure réseau avec le même en-tête
// Idempotency-Key reçoit la réponse d'origine, sans double effet.
package idempotency

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"regexp"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/seal"
)

var keyRe = regexp.MustCompile(`^[A-Za-z0-9._:-]{8,128}$`)

const (
	maxStored     = 256 << 10
	staleInFlight = 2 * time.Minute
)

type recorder struct {
	http.ResponseWriter
	status int
	buf    bytes.Buffer
	over   bool
}

func (r *recorder) WriteHeader(code int) {
	if r.status == 0 {
		r.status = code
	}
	r.ResponseWriter.WriteHeader(code)
}
func (r *recorder) Write(b []byte) (int, error) {
	if r.status == 0 {
		r.status = http.StatusOK
	}
	if r.buf.Len()+len(b) > maxStored {
		r.over = true
	} else {
		r.buf.Write(b)
	}
	return r.ResponseWriter.Write(b)
}
func (r *recorder) Unwrap() http.ResponseWriter { return r.ResponseWriter }

// Middleware s'applique après l'authentification. Sans en-tête, la requête passe telle quelle.
func Middleware(d *db.DB) httpx.Middleware {
	return func(next httpx.HandlerFunc) httpx.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			key := r.Header.Get("Idempotency-Key")
			p := httpx.PrincipalFrom(r.Context())
			if key == "" || p == nil {
				return next(w, r)
			}
			if !keyRe.MatchString(key) {
				return apperr.BadRequest("Idempotency-Key invalide (8 à 128 caractères alphanumériques).")
			}
			body, err := io.ReadAll(r.Body)
			if err != nil {
				return err
			}
			r.Body = io.NopCloser(bytes.NewReader(body))
			hash := seal.HashHex(r.Method, r.URL.Path, string(body))

			state, err := claim(r.Context(), d, p.UserID, key, r.Method, r.URL.Path, hash)
			if err != nil {
				return err
			}
			switch {
			case state.mismatch:
				return apperr.Unprocessable("Cette Idempotency-Key a déjà servi pour une requête différente.")
			case state.replay:
				w.Header().Set("Idempotent-Replay", "true")
				return httpx.Raw(w, state.status, state.response)
			case state.inFlight:
				return apperr.Conflict("Une requête identique est déjà en cours de traitement.")
			}

			rec := &recorder{ResponseWriter: w}
			err = next(rec, r)
			ctx := context.WithoutCancel(r.Context())
			if err != nil {
				// l'erreur sera écrite par la couche supérieure : on enregistre sa forme publique
				ae := apperr.From(err)
				if ae.Status >= 500 {
					release(ctx, d, p.UserID, key)
					return err
				}
				b, _ := json.Marshal(map[string]any{"error": ae.Message, "code": ae.Code, "details": ae.Details})
				complete(ctx, d, p.UserID, key, ae.Status, b)
				return err
			}
			if rec.status >= 500 || rec.over {
				release(ctx, d, p.UserID, key)
				return nil
			}
			if rec.status == 0 {
				rec.status = http.StatusOK
			}
			complete(ctx, d, p.UserID, key, rec.status, rec.buf.Bytes())
			return nil
		}
	}
}

type claimState struct {
	mismatch, replay, inFlight bool
	status                     int
	response                   json.RawMessage
}

func claim(ctx context.Context, d *db.DB, user, key, method, path, hash string) (claimState, error) {
	var st claimState
	for attempt := 0; attempt < 2; attempt++ {
		tag, err := d.Service().Exec(ctx, `insert into public.api_idempotency_keys(user_id, key, method, path, request_hash)
			values ($1::uuid, $2, $3, $4, $5) on conflict do nothing`, user, key, method, path, hash)
		if err != nil {
			return st, err
		}
		if tag.RowsAffected() == 1 {
			return st, nil // première exécution
		}
		var reqHash string
		var status *int
		var resp []byte
		var created time.Time
		err = d.Service().QueryRow(ctx, `select request_hash, status, response, created_at from public.api_idempotency_keys
			where user_id=$1::uuid and key=$2`, user, key).Scan(&reqHash, &status, &resp, &created)
		if err == pgx.ErrNoRows {
			continue // supprimée entre-temps (échec 5xx) : on retente la prise
		}
		if err != nil {
			return st, err
		}
		switch {
		case reqHash != hash:
			st.mismatch = true
		case status != nil:
			st.replay, st.status, st.response = true, *status, resp
		case time.Since(created) > staleInFlight:
			release(ctx, d, user, key)
			continue
		default:
			st.inFlight = true
		}
		return st, nil
	}
	st.inFlight = true
	return st, nil
}

func complete(ctx context.Context, d *db.DB, user, key string, status int, body []byte) {
	if len(body) == 0 {
		body = []byte("null")
	}
	_, _ = d.Service().Exec(ctx, `update public.api_idempotency_keys set status=$3, response=$4::jsonb, completed_at=now()
		where user_id=$1::uuid and key=$2`, user, key, status, string(body))
}

func release(ctx context.Context, d *db.DB, user, key string) {
	_, _ = d.Service().Exec(ctx, "delete from public.api_idempotency_keys where user_id=$1::uuid and key=$2", user, key)
}

// Purge supprime les clés de plus de 48 h.
func Purge(ctx context.Context, d *db.DB) {
	_, _ = d.Service().Exec(ctx, "delete from public.api_idempotency_keys where created_at < now() - interval '48 hours'")
}
