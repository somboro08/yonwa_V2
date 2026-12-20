package auth

import (
	"context"
	"log/slog"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

// Guard authentifie les requêtes : signature du jeton, session non révoquée,
// rôles (admin/artisan) lus en base avec un cache court.
type Guard struct {
	verifier *Verifier
	db       *db.DB
	log      *slog.Logger
	roleTTL  time.Duration

	mu      sync.Mutex
	roles   map[string]roleEntry
	revoked map[string]time.Time // session_id -> expiration de l'entrée de cache
	checked map[string]time.Time // session_id non révoquée -> prochaine revérification
}

type roleEntry struct {
	admin, artisan bool
	until          time.Time
}

func NewGuard(v *Verifier, d *db.DB, roleTTL time.Duration, log *slog.Logger) *Guard {
	if roleTTL <= 0 {
		roleTTL = 30 * time.Second
	}
	return &Guard{verifier: v, db: d, log: log, roleTTL: roleTTL,
		roles: map[string]roleEntry{}, revoked: map[string]time.Time{}, checked: map[string]time.Time{}}
}

// revocationRecheck : délai maximal pour qu'une révocation faite sur une autre
// instance soit prise en compte ici.
const revocationRecheck = 5 * time.Second

func bearer(h string) string {
	if len(h) > 7 && strings.EqualFold(h[:7], "bearer ") {
		return strings.TrimSpace(h[7:])
	}
	return ""
}

// Authenticate exige un jeton valide. Si optional, une requête sans jeton passe
// anonyme, mais un jeton fourni et invalide reste rejeté.
func (g *Guard) Authenticate(optional bool) httpx.Middleware {
	return func(next httpx.HandlerFunc) httpx.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			raw := bearer(r.Header.Get("Authorization"))
			if raw == "" {
				if optional {
					return next(w, r)
				}
				return apperr.Unauthorized("")
			}
			p, err := g.Resolve(r.Context(), raw)
			if err != nil {
				return err
			}
			return next(w, r.WithContext(httpx.WithPrincipal(r.Context(), p)))
		}
	}
}

// Resolve valide un jeton d'accès et construit l'identité complète.
func (g *Guard) Resolve(ctx context.Context, raw string) (*httpx.Principal, error) {
	id, err := g.verifier.Verify(ctx, raw)
	if err != nil {
		return nil, apperr.Unauthorized("Session invalide ou expirée.").Wrap(err)
	}
	if id.SessionID != "" {
		revoked, err := g.isRevoked(ctx, id.SessionID)
		if err != nil {
			// Impossible de vérifier : on n'ouvre pas l'accès par défaut.
			return nil, apperr.Unavailable("").Wrap(err)
		}
		if revoked {
			return nil, apperr.Unauthorized("Session terminée. Reconnecte-toi.")
		}
	}
	admin, artisan, err := g.rolesFor(ctx, id.UserID)
	if err != nil {
		return nil, err
	}
	return &httpx.Principal{UserID: id.UserID, Email: id.Email, SessionID: id.SessionID, Token: raw,
		IsAdmin: admin, IsArtisan: artisan, ExpiresAt: id.ExpiresAt}, nil
}

func (g *Guard) isRevoked(ctx context.Context, sid string) (bool, error) {
	now := time.Now()
	g.mu.Lock()
	if until, ok := g.revoked[sid]; ok && now.Before(until) {
		g.mu.Unlock()
		return true, nil
	}
	if next, ok := g.checked[sid]; ok && now.Before(next) {
		g.mu.Unlock()
		return false, nil
	}
	g.mu.Unlock()

	var exp *time.Time
	err := g.db.Service().QueryRow(ctx, "select expires_at from public.api_revoked_sessions where session_id = $1", sid).Scan(&exp)
	g.mu.Lock()
	defer g.mu.Unlock()
	switch {
	case err == nil:
		until := now.Add(time.Hour)
		if exp != nil && exp.Before(until) {
			until = *exp
		}
		g.revoked[sid] = until
		return true, nil
	case err == pgx.ErrNoRows:
		g.checked[sid] = now.Add(revocationRecheck)
		if len(g.checked) > 20000 { // borne mémoire
			g.checked = map[string]time.Time{}
		}
		return false, nil
	}
	return false, err
}

// Revoke invalide immédiatement une session sur toutes les instances.
func (g *Guard) Revoke(ctx context.Context, sessionID, userID string, expires time.Time) error {
	if sessionID == "" {
		return nil
	}
	if expires.IsZero() || expires.Before(time.Now()) {
		expires = time.Now().Add(time.Hour)
	}
	_, err := g.db.Service().Exec(ctx, `insert into public.api_revoked_sessions(session_id, user_id, expires_at)
		values ($1, nullif($2,'')::uuid, $3) on conflict (session_id) do nothing`, sessionID, userID, expires)
	if err != nil {
		return err
	}
	g.mu.Lock()
	g.revoked[sessionID] = expires
	delete(g.checked, sessionID)
	g.mu.Unlock()
	return nil
}

// PurgeRevocations supprime les révocations dont le jeton a expiré.
func (g *Guard) PurgeRevocations(ctx context.Context) {
	_, _ = g.db.Service().Exec(ctx, "delete from public.api_revoked_sessions where expires_at < now()")
}

func (g *Guard) rolesFor(ctx context.Context, uid string) (admin, artisan bool, err error) {
	now := time.Now()
	g.mu.Lock()
	if e, ok := g.roles[uid]; ok && now.Before(e.until) {
		g.mu.Unlock()
		return e.admin, e.artisan, nil
	}
	g.mu.Unlock()
	err = g.db.Service().QueryRow(ctx, "select coalesce(is_admin,false), coalesce(is_artisan,false) from public.profiles where id = $1::uuid", uid).Scan(&admin, &artisan)
	if err != nil && err != pgx.ErrNoRows {
		return false, false, err
	}
	g.mu.Lock()
	if len(g.roles) > 20000 {
		g.roles = map[string]roleEntry{}
	}
	g.roles[uid] = roleEntry{admin: admin, artisan: artisan, until: now.Add(g.roleTTL)}
	g.mu.Unlock()
	return admin, artisan, nil
}

// InvalidateRoles force la relecture des rôles (après une approbation d'artisan, par ex.).
func (g *Guard) InvalidateRoles(uid string) {
	g.mu.Lock()
	delete(g.roles, uid)
	g.mu.Unlock()
}

// RequireAdmin / RequireArtisan s'appliquent après Authenticate.
func RequireAdmin() httpx.Middleware {
	return func(next httpx.HandlerFunc) httpx.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			p, err := httpx.MustPrincipal(r)
			if err != nil {
				return err
			}
			if !p.IsAdmin {
				return apperr.Forbidden("Réservé aux administrateurs.")
			}
			return next(w, r)
		}
	}
}

func RequireArtisan() httpx.Middleware {
	return func(next httpx.HandlerFunc) httpx.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) error {
			p, err := httpx.MustPrincipal(r)
			if err != nil {
				return err
			}
			if !p.IsArtisan && !p.IsAdmin {
				return apperr.Forbidden("Réservé aux artisans.")
			}
			return next(w, r)
		}
	}
}
