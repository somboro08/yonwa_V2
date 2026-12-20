#!/usr/bin/env bash
# Charge dans une base PostgreSQL vierge : shim Supabase + migrations du dépôt + migrations de l'API + données de test.
# Usage : DATABASE_URL=postgres://user:pass@host/db backend/scripts/load_schema.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
: "${DATABASE_URL:?DATABASE_URL requis}"
P=(psql "$DATABASE_URL" -q)
"${P[@]}" -f "$ROOT/backend/scripts/supabase_shim.sql" >/dev/null 2>&1 || true
for f in "$ROOT"/supabase/migrations/*.sql; do
  perl -0pe 's/create policy if not exists\s+("[^"]+"|\w+)\s+on\s+([\w.]+)/drop policy if exists $1 on $2;\ncreate policy $1 on $2/gi' "$f" | "${P[@]}" >/dev/null 2>&1 || true
done
for f in "$ROOT"/backend/migrations/*.sql; do "${P[@]}" -v ON_ERROR_STOP=1 -f "$f" >/dev/null; done
"${P[@]}" -v ON_ERROR_STOP=1 -f "$ROOT/backend/scripts/seed_test.sql"
echo "schéma chargé"
