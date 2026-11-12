#!/bin/sh
# Runs every backend check inside the "test" Compose profile container (CONTRIBUTING.md):
# lint, type check, unit tests, e2e tests. The e2e suites use their own database
# (finbardo_test, recreated from scratch by test/global-setup.ts) and the fake GIS client.
set -eu
LOCK_HASH="$(sha256sum package-lock.json | cut -d' ' -f1)"
if [ "$(cat node_modules/.finbardo-lock-hash 2>/dev/null || true)" != "$LOCK_HASH" ]; then
  echo "==> Installing dependencies"
  npm ci
  echo "$LOCK_HASH" > node_modules/.finbardo-lock-hash
fi
npx prisma generate
echo "==> Lint";        npm run lint:check
echo "==> Type check";  npm run typecheck
echo "==> Unit tests";  npm test
echo "==> E2E tests";   npm run test:e2e
echo "==> All backend checks passed"
