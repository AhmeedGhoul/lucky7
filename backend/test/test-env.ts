import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { parseEnv } from 'node:util';

/**
 * E2E tests use their own database (finbardo_test) so they never touch dev data.
 * Set before anything loads .env: ConfigModule never overrides variables that already exist.
 */
export const TEST_DATABASE_URL =
  process.env.TEST_DATABASE_URL ??
  'postgresql://finbardo:finbardo@localhost:5432/finbardo_test?schema=public';

process.env.DATABASE_URL = TEST_DATABASE_URL;

// A fixed secret for tests only (real secrets live in .env, never in code).
process.env.JWT_ACCESS_SECRET ??=
  'test-only-secret-that-is-long-enough-1234567890';

// The suites send far more requests per minute than real users; security.e2e-spec.ts tests the limits.
process.env.THROTTLE_LIMIT ??= '100000';
process.env.REFRESH_LIMIT ??= '100000';

// GIS sync: never the real API or token in tests (overrides .env). Suites that need the sync
// turn it on themselves and replace the GIS client with test/fake-gis.ts.
process.env.EXCHANGE_SYNC_ENABLED = 'false';
process.env.EXPA_API_URL = 'http://gis.test.invalid/graphql';
process.env.EXPA_API_TOKEN = 'fake-gis-token-NEVER-LOG-3b8e1f9a7c5d';
process.env.EXPA_LC_ID = '1270';

// Object storage: a dedicated test bucket, so e2e uploads never mix with dev receipts.
// The local server's credentials come only from backend/.env (never from code); without them
// attachments.e2e-spec.ts can't reach RustFS and uses its in-memory fake instead.
const S3_KEYS = ['S3_ENDPOINT', 'S3_ACCESS_KEY', 'S3_SECRET_KEY'] as const;
try {
  const dotEnv = parseEnv(readFileSync(join(__dirname, '..', '.env'), 'utf8'));
  for (const key of S3_KEYS) process.env[key] ??= dotEnv[key];
} catch {
  // no backend/.env: the placeholders below are used
}
process.env.S3_ENDPOINT ??= 'http://localhost:9000';
process.env.S3_ACCESS_KEY ??= 'no-storage-configured';
process.env.S3_SECRET_KEY ??= 'no-storage-configured';
process.env.S3_BUCKET = 'finbardo-test';
