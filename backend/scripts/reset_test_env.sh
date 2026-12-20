#!/usr/bin/env bash
# Recrée la base locale complète : Supabase (shim + migrations), migrations de l'API, données de test.
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/testdb.sh
P="postgres://postgres@/yonwa?host=/tmp/pg&port=5433"
for f in migrations/0001_api_core.sql migrations/0002_payments_checkout.sql; do psql "$P" -q -v ON_ERROR_STOP=1 -f "$f" >/dev/null; done
psql "$P" -q -v ON_ERROR_STOP=1 -f scripts/seed_test.sql
echo "base de test prête"
