// Package audit enregistre les actions sensibles (connexion, paiement, validation
// de ticket, décisions d'administration) dans api_audit_log.
package audit

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"

	"github.com/somboro08/yonwa_v2/backend/internal/platform/db"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/httpx"
)

type Logger struct {
	db  *db.DB
	log *slog.Logger
	ip  *httpx.ClientIP
}

func New(d *db.DB, ip *httpx.ClientIP, log *slog.Logger) *Logger {
	return &Logger{db: d, ip: ip, log: log}
}

// Record ne fait jamais échouer la requête : une erreur d'audit est journalisée.
func (l *Logger) Record(r *http.Request, action, entity, entityID string, meta map[string]any) {
	actor := ""
	if p := httpx.PrincipalFrom(r.Context()); p != nil {
		actor = p.UserID
	}
	l.RecordAs(r.Context(), actor, l.ip.Resolve(r), httpx.RequestID(r.Context()), action, entity, entityID, meta)
}

func (l *Logger) RecordAs(ctx context.Context, actor, ip, requestID, action, entity, entityID string, meta map[string]any) {
	if meta == nil {
		meta = map[string]any{}
	}
	b, _ := json.Marshal(meta)
	_, err := l.db.Service().Exec(context.WithoutCancel(ctx), `insert into public.api_audit_log
		(actor_id, action, entity, entity_id, ip, request_id, meta)
		values (nullif($1,'')::uuid, $2, nullif($3,''), nullif($4,''), $5, $6, $7::jsonb)`,
		actor, action, entity, entityID, ip, requestID, string(b))
	if err != nil {
		l.log.Error("audit : écriture impossible", "action", action, "err", err)
	}
}
