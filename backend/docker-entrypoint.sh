#!/bin/sh
# Start-up for the FinBardo API container: migrate, seed, first account, (demo), then serve.
# Any failing step stops the container with a readable message (see `docker compose logs api`).
set -eu

fail() {
  echo ""
  echo "=================================================================="
  echo " FinBardo could not start: $1"
  echo ""
  echo " $2"
  echo " The full error is printed above this box."
  echo "=================================================================="
  exit 1
}

step() {
  label="$1"; hint="$2"; shift 2
  echo "==> $label"
  "$@" || fail "$label failed." "$hint"
}

step "Applying database migrations" \
  "Check that the postgres container is running and healthy (docker compose ps)." \
  npx prisma migrate deploy

step "Seeding reference data (Chart of Accounts)" \
  "The database is reachable but seeding failed. Send this log to the maintainer." \
  npx prisma db seed

step "Creating the first VP Finance account (only if there are no users)" \
  "Fix FIRST_VP_EMAIL / FIRST_VP_NAME / FIRST_VP_PASSWORD in backend/.env, then run the start command again." \
  npx ts-node prisma/bootstrap-first-vp.ts

if [ "${SEED_DEMO:-false}" = "true" ]; then
  if [ "${NODE_ENV:-}" = "production" ]; then
    fail "SEED_DEMO=true is refused when NODE_ENV=production." \
      "Set SEED_DEMO=false in backend/.env."
  fi
  step "Loading demo data (SEED_DEMO=true)" \
    "Demo data could not be loaded. Set SEED_DEMO=false to start without it, and send this log to the maintainer." \
    npx ts-node prisma/seed-demo.ts --if-missing
fi

echo "==> Starting the API on ${HOST:-0.0.0.0}:${PORT:-3000}"
exec node dist/main
