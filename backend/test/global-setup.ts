import { execSync } from 'node:child_process';
import { TEST_DATABASE_URL } from './test-env';

/**
 * Runs once before all e2e tests: drops and recreates the test database schema,
 * applies every migration, then runs the seed (Chart of Accounts).
 * The ledger is append-only, so a fresh database is the only way to start clean.
 */
export default function globalSetup(): void {
  execSync('npx prisma migrate reset --force', {
    stdio: 'inherit',
    env: { ...process.env, DATABASE_URL: TEST_DATABASE_URL },
  });
}
