#!/bin/sh
# Start-up for the FinBardo API container: migrate, seed, first account, (demo), then serve.
# Any failing step stops the container with a readable message (see `docker compose logs api`).
#   docker-entrypoint.sh       run-only "app" profile: serves the compiled build (node dist/main)
#   docker-entrypoint.sh dev   "dev" profile: source is bind-mounted, serves with hot reload
#   docker-entrypoint.sh tasks migrations, seed and first account only, then exit (V32)
#   STARTUP_TASKS=skip         "app" profile without the tasks: starts at once (Cloud Run, V32)
set -eu

MODE="${1:-app}"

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

if [ "$MODE" = "dev" ]; then
  # node_modules lives in a named volume: reinstall only when package-lock.json changed.
  LOCK_HASH="$(sha256sum package-lock.json | cut -d' ' -f1)"
  if [ "$(cat node_modules/.finbardo-lock-hash 2>/dev/null || true)" != "$LOCK_HASH" ]; then
    step "Installing dependencies (package-lock.json changed)" \
      "npm ci failed. Check your network, then run the start command again." \
      npm ci
    echo "$LOCK_HASH" > node_modules/.finbardo-lock-hash
  fi
  step "Generating the Prisma client" \
    "prisma generate failed. Check prisma/schema.prisma." \
    npx prisma generate
fi

# V32: STARTUP_TASKS=skip starts the API at once (Cloud Run, which starts a fresh container on
# every wake-up): migrations, seed and the first account are applied by the deploy step instead
# (the Render service, or `docker-entrypoint.sh tasks` run once), never on each start.
if [ "${STARTUP_TASKS:-run}" = "skip" ] && [ "$MODE" = "app" ]; then
  echo "==> Starting the API on ${HOST:-0.0.0.0}:${PORT:-3000} (start-up tasks skipped)"
  exec node dist/main
fi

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

# `docker-entrypoint.sh tasks`: migrations, seed and first account only (a one-off deploy job).
if [ "$MODE" = "tasks" ]; then
  echo "==> Start-up tasks done"
  exit 0
fi

if [ "$MODE" = "dev" ]; then
  echo "==> Starting the API with hot reload on ${HOST:-0.0.0.0}:${PORT:-3000}"
  # dist/ is a Docker volume (keeps root-owned build files out of your folder) and a volume
  # mountpoint can't be deleted, so the dev config keeps the folder instead of removing it.
  exec npx nest start --watch --config nest-cli.dev.json
fi

echo "==> Starting the API on ${HOST:-0.0.0.0}:${PORT:-3000}"
exec node dist/main
