/**
 * E2E tests use their own database (finbardo_test) so they never touch dev data.
 * Set before anything loads .env: ConfigModule never overrides variables that already exist.
 */
export const TEST_DATABASE_URL =
  process.env.TEST_DATABASE_URL ??
  'postgresql://finbardo:finbardo@localhost:5432/finbardo_test?schema=public';

process.env.DATABASE_URL = TEST_DATABASE_URL;
