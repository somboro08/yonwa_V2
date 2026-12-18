#!/usr/bin/env bash
# Prépare une base PostgreSQL locale (port 5433) avec le schéma Supabase rejoué.
# Usage : backend/scripts/testdb.sh   puis   TEST_DATABASE_URL=postgres://postgres@/yonwa?host=/tmp/pg\&port=5433 go test ./...
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PGBIN="${PGBIN:-/usr/lib/postgresql/16/bin}"
DIR="${PGDIR:-/tmp/pg}"
mkdir -p "$DIR" && chown -R postgres "$DIR" 2>/dev/null || true
if ! su postgres -c "$PGBIN/pg_ctl -D $DIR/data status" >/dev/null 2>&1; then
  [ -d "$DIR/data" ] || su postgres -c "$PGBIN/initdb -D $DIR/data -A trust >/dev/null"
  su postgres -c "$PGBIN/pg_ctl -D $DIR/data -o '-p 5433 -k $DIR' -l $DIR/log -w start" >/dev/null
fi
P="psql -h $DIR -p 5433 -U postgres -q"
$P -c "drop database if exists yonwa" -c "create database yonwa" 2>/dev/null
P="$P -d yonwa"
$P -f "$ROOT/backend/scripts/supabase_shim.sql" >/dev/null 2>&1 || true
for f in "$ROOT"/supabase/migrations/*.sql; do
  perl -0pe 's/create policy if not exists\s+("[^"]+"|\w+)\s+on\s+([\w.]+)/drop policy if exists $1 on $2;\ncreate policy $1 on $2/gi' "$f" | $P >/dev/null 2>&1 || true
done
echo "base prête : postgres://postgres@/yonwa?host=$DIR&port=5433"
