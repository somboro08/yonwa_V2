// Package migrate applique les migrations SQL propres au backend (tables
// api_*, fonctions de règlement de paiement...). Elles sont embarquées dans le
// binaire, appliquées dans l'ordre, une transaction par fichier, sous verrou
// consultatif pour qu'un seul réplica migre à la fois. Les migrations Supabase
// (dossier supabase/migrations) restent la source de vérité du schéma métier.
package migrate

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io/fs"
	"log/slog"
	"sort"
	"strings"

	"github.com/jackc/pgx/v5/pgxpool"
)

const lockKey int64 = 7_262_026_001

type Result struct {
	Applied []string
	Skipped int
}

// Up applique toutes les migrations non encore appliquées.
func Up(ctx context.Context, pool *pgxpool.Pool, files fs.FS, log *slog.Logger) (Result, error) {
	var res Result
	entries, err := fs.Glob(files, "*.sql")
	if err != nil {
		return res, err
	}
	sort.Strings(entries)

	conn, err := pool.Acquire(ctx)
	if err != nil {
		return res, err
	}
	defer conn.Release()

	if _, err := conn.Exec(ctx, "select pg_advisory_lock($1)", lockKey); err != nil {
		return res, fmt.Errorf("verrou de migration : %w", err)
	}
	defer func() {
		_, _ = conn.Exec(context.WithoutCancel(ctx), "select pg_advisory_unlock($1)", lockKey)
	}()

	if _, err := conn.Exec(ctx, `create table if not exists public.api_schema_migrations (
		version text primary key,
		checksum text not null,
		applied_at timestamptz not null default now())`); err != nil {
		return res, err
	}
	if _, err := conn.Exec(ctx, "alter table public.api_schema_migrations enable row level security"); err != nil {
		return res, err
	}

	for _, name := range entries {
		body, err := fs.ReadFile(files, name)
		if err != nil {
			return res, err
		}
		sum := sha256.Sum256(body)
		checksum := hex.EncodeToString(sum[:])
		version := strings.TrimSuffix(name, ".sql")

		var existing string
		err = conn.QueryRow(ctx, "select checksum from public.api_schema_migrations where version = $1", version).Scan(&existing)
		if err == nil {
			if existing != checksum {
				return res, fmt.Errorf("la migration %s a été modifiée après application (checksum différent)", version)
			}
			res.Skipped++
			continue
		}

		tx, err := conn.Begin(ctx)
		if err != nil {
			return res, err
		}
		if _, err := tx.Exec(ctx, string(body)); err != nil {
			_ = tx.Rollback(ctx)
			return res, fmt.Errorf("migration %s : %w", version, err)
		}
		if _, err := tx.Exec(ctx, "insert into public.api_schema_migrations(version, checksum) values ($1, $2)", version, checksum); err != nil {
			_ = tx.Rollback(ctx)
			return res, err
		}
		if err := tx.Commit(ctx); err != nil {
			return res, err
		}
		log.Info("migration appliquée", "version", version)
		res.Applied = append(res.Applied, version)
	}
	return res, nil
}
