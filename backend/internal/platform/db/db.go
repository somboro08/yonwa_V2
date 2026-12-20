// Package db encapsule PostgreSQL (Supabase) : pool principal et réplica de
// lecture optionnel, transactions avec reprise automatique, et exécution « en
// tant qu'utilisateur » pour que les politiques RLS de Supabase restent une
// seconde ligne de défense derrière les contrôles de l'API.
package db

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/somboro08/yonwa_v2/backend/internal/platform/apperr"
)

// Q est l'interface commune au pool et aux transactions.
type Q interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Exec(ctx context.Context, sql string, args ...any) (pgconn.CommandTag, error)
}

type DB struct {
	primary *pgxpool.Pool
	replica *pgxpool.Pool // nil si absent
}

type Options struct {
	URL         string
	ReplicaURL  string
	MaxConns    int32
	MinConns    int32
	ExecMode    string
	AppName     string
	ConnectWait time.Duration
}

func Open(ctx context.Context, o Options) (*DB, error) {
	p, err := openPool(ctx, o.URL, o)
	if err != nil {
		return nil, fmt.Errorf("base principale : %w", err)
	}
	d := &DB{primary: p}
	if o.ReplicaURL != "" {
		r, err := openPool(ctx, o.ReplicaURL, o)
		if err != nil {
			// la réplica est une optimisation : on continue sur la principale
			d.replica = nil
		} else {
			d.replica = r
		}
	}
	return d, nil
}

func openPool(ctx context.Context, url string, o Options) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		return nil, errors.New("URL de base de données invalide")
	}
	cfg.MaxConns = max32(o.MaxConns, 4)
	cfg.MinConns = o.MinConns
	cfg.MaxConnLifetime = 30 * time.Minute
	cfg.MaxConnLifetimeJitter = 5 * time.Minute
	cfg.MaxConnIdleTime = 5 * time.Minute
	cfg.HealthCheckPeriod = 30 * time.Second
	if o.AppName != "" {
		cfg.ConnConfig.RuntimeParams["application_name"] = o.AppName
	}
	cfg.ConnConfig.RuntimeParams["statement_timeout"] = "20000"
	cfg.ConnConfig.RuntimeParams["idle_in_transaction_session_timeout"] = "30000"
	// Compatible avec les poolers en mode transaction (Supavisor/pgbouncer) :
	// pas d'instructions préparées nommées côté session par défaut.
	switch o.ExecMode {
	case "simple":
		cfg.ConnConfig.DefaultQueryExecMode = pgx.QueryExecModeSimpleProtocol
	case "cache_statement":
		cfg.ConnConfig.DefaultQueryExecMode = pgx.QueryExecModeCacheStatement
	default:
		cfg.ConnConfig.DefaultQueryExecMode = pgx.QueryExecModeExec
	}
	wait := o.ConnectWait
	if wait == 0 {
		wait = 10 * time.Second
	}
	cctx, cancel := context.WithTimeout(ctx, wait)
	defer cancel()
	pool, err := pgxpool.NewWithConfig(cctx, cfg)
	if err != nil {
		return nil, err
	}
	if err := pool.Ping(cctx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("ping : %w", err)
	}
	return pool, nil
}

func max32(a, b int32) int32 {
	if a > b {
		return a
	}
	return b
}

func (d *DB) Close() {
	d.primary.Close()
	if d.replica != nil {
		d.replica.Close()
	}
}

// Ping vérifie la base principale (readiness).
func (d *DB) Ping(ctx context.Context) error { return d.primary.Ping(ctx) }

// Pool expose le pool principal (migrations, tests).
func (d *DB) Pool() *pgxpool.Pool { return d.primary }

// Service renvoie un accès direct avec les droits du rôle de connexion
// (équivalent service_role). À réserver aux opérations système et aux RPC
// réservées au service.
func (d *DB) Service() Q { return d.primary }

// Read renvoie la réplica si elle existe, sinon la base principale. Pour des
// lectures qui tolèrent un léger retard de réplication uniquement.
func (d *DB) Read() Q {
	if d.replica != nil {
		return d.replica
	}
	return d.primary
}

const maxTxAttempts = 3

// Tx exécute fn dans une transaction, rejouée si la base signale un conflit de
// sérialisation ou un interblocage (fn doit donc être idempotente).
func (d *DB) Tx(ctx context.Context, fn func(tx Q) error) error {
	return d.tx(ctx, "", fn)
}

// ServiceTx exécute fn dans une transaction qui porte le rôle « service_role » (comme la clé service de
// Supabase) : nécessaire pour écrire dans les tables protégées par des triggers `auth.role()`.
// Le réglage est local à la transaction, donc compatible avec un pooler en mode transaction.
func (d *DB) ServiceTx(ctx context.Context, fn func(tx Q) error) error {
	return d.Tx(ctx, func(tx Q) error {
		if _, err := tx.Exec(ctx, "select set_config('request.jwt.claim.role', 'service_role', true)"); err != nil {
			return err
		}
		return fn(tx)
	})
}

// AsUser exécute fn dans une transaction avec le rôle `authenticated` et les
// claims JWT de l'utilisateur : auth.uid() et les politiques RLS s'appliquent.
func (d *DB) AsUser(ctx context.Context, userID string, fn func(tx Q) error) error {
	if userID == "" {
		return apperr.Unauthorized("")
	}
	return d.tx(ctx, userID, fn)
}

func (d *DB) tx(ctx context.Context, userID string, fn func(tx Q) error) error {
	var err error
	for attempt := 1; attempt <= maxTxAttempts; attempt++ {
		err = d.txOnce(ctx, userID, fn)
		if err == nil || !apperr.IsTransientPG(err) || attempt == maxTxAttempts {
			return err
		}
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(time.Duration(attempt) * 40 * time.Millisecond):
		}
	}
	return err
}

func (d *DB) txOnce(ctx context.Context, userID string, fn func(tx Q) error) error {
	tx, err := d.primary.BeginTx(ctx, pgx.TxOptions{})
	if err != nil {
		return err
	}
	committed := false
	defer func() {
		if !committed {
			rbCtx, cancel := context.WithTimeout(context.WithoutCancel(ctx), 3*time.Second)
			defer cancel()
			_ = tx.Rollback(rbCtx)
		}
	}()
	if userID != "" {
		claims, _ := json.Marshal(map[string]any{"sub": userID, "role": "authenticated", "aud": "authenticated"})
		if _, err := tx.Exec(ctx, "select set_config('request.jwt.claim.sub', $1, true), set_config('request.jwt.claim.role', 'authenticated', true), set_config('request.jwt.claims', $2, true)", userID, string(claims)); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, "set local role authenticated"); err != nil {
			return err
		}
	}
	if err := fn(tx); err != nil {
		return err
	}
	if err := tx.Commit(ctx); err != nil {
		return err
	}
	committed = true
	return nil
}

// ---------------------------------------------------------------------------
// Aides JSON : le SQL construit le JSON, l'API le relaie sans reconstruction
// de structures. Les noms de colonnes restent ceux de Supabase (snake_case),
// donc les modèles `fromJson` existants des clients continuent de fonctionner.

// wrap encadre la requête : un SELECT devient une sous-requête, un INSERT/UPDATE/DELETE ... RETURNING
// une CTE (Postgres n'accepte pas le DML dans une sous-requête).
func wrap(prefix, sql string) string {
	head := strings.ToLower(strings.TrimSpace(sql))
	for _, k := range []string{"insert", "update", "delete"} {
		if strings.HasPrefix(head, k+" ") {
			return "with t as (" + sql + ") " + prefix + "t"
		}
	}
	return prefix + "(" + sql + ") t"
}

// Rows renvoie un tableau JSON des lignes de la requête.
func Rows(ctx context.Context, q Q, sql string, args ...any) (json.RawMessage, error) {
	var out []byte
	err := q.QueryRow(ctx, wrap("select coalesce(jsonb_agg(to_jsonb(t)), '[]'::jsonb) from ", sql), args...).Scan(&out)
	if err != nil {
		return nil, err
	}
	return out, nil
}

// Row renvoie un objet JSON ; apperr.NotFound si aucune ligne.
func Row(ctx context.Context, q Q, sql string, args ...any) (json.RawMessage, error) {
	var out []byte
	err := q.QueryRow(ctx, wrap("select to_jsonb(t) from ", sql)+" limit 1", args...).Scan(&out)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, apperr.NotFound("")
	}
	if err != nil {
		return nil, err
	}
	return out, nil
}

// Scalar lit une valeur unique.
func Scalar[T any](ctx context.Context, q Q, sql string, args ...any) (T, error) {
	var v T
	err := q.QueryRow(ctx, sql, args...).Scan(&v)
	return v, err
}

// Exists renvoie true si la requête retourne au moins une ligne.
func Exists(ctx context.Context, q Q, sql string, args ...any) (bool, error) {
	return Scalar[bool](ctx, q, "select exists("+sql+")", args...)
}

// Args construit les paramètres $n de manière sûre pour les requêtes dynamiques.
type Args struct{ vals []any }

// Add enregistre une valeur et renvoie son placeholder ($1, $2...).
func (a *Args) Add(v any) string {
	a.vals = append(a.vals, v)
	return fmt.Sprintf("$%d", len(a.vals))
}
func (a *Args) Values() []any { return a.vals }

// SetClause construit "col = $n, ..." à partir d'une liste blanche de colonnes.
// Les clés absentes de allowed sont ignorées (jamais interpolées dans le SQL).
func SetClause(fields map[string]any, allowed map[string]string, a *Args) (string, error) {
	var parts []string
	for _, col := range sortedKeys(allowed) {
		v, ok := fields[col]
		if !ok {
			continue
		}
		cast := allowed[col]
		parts = append(parts, fmt.Sprintf("%s = %s%s", col, a.Add(v), cast))
	}
	if len(parts) == 0 {
		return "", apperr.BadRequest("Aucun champ modifiable fourni.")
	}
	return strings.Join(parts, ", "), nil
}

func sortedKeys(m map[string]string) []string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	for i := 1; i < len(keys); i++ {
		for j := i; j > 0 && keys[j-1] > keys[j]; j-- {
			keys[j-1], keys[j] = keys[j], keys[j-1]
		}
	}
	return keys
}
