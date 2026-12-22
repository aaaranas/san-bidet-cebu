#!/bin/bash
# Applies every migration (twice, to prove they are idempotent) to a throwaway
# database and checks the security rules. Needs a local Postgres with PostGIS
# and a superuser connection via the usual PG* variables.
set -euo pipefail
cd "$(dirname "$0")"
DB="sanbidet_test_$$"
createdb "$DB"
trap 'dropdb "$DB"' EXIT
run() { psql -v ON_ERROR_STOP=1 -qXAt --single-transaction -d "$DB" -f "$1"; }
export PGOPTIONS='-c client_min_messages=error'
run supabase_stub.sql
for pass in 1 2; do
  for f in ../migrations/*.sql; do run "$f"; done
done
run policies_test.sql
