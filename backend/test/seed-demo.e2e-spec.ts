import { PrismaClient } from '@prisma/client';
import { spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { TEST_DATABASE_URL } from './test-env';

/**
 * Runs `npm run seed:demo` as a real process against a throwaway schema in the test database,
 * so it never touches dev data or the schema the other e2e suites share.
 */
const schema = `demo_${randomUUID().replace(/-/g, '').slice(0, 12)}`;
const url = TEST_DATABASE_URL.replace(/schema=[^&]+/, `schema=${schema}`);

function run(cmd: string, args: string[], env: Record<string, string> = {}) {
  const r = spawnSync(cmd, args, {
    cwd: `${__dirname}/..`,
    env: { ...process.env, DATABASE_URL: url, ...env },
    encoding: 'utf8',
  });
  return { code: r.status, out: `${r.stdout}\n${r.stderr}` };
}

/** Reads "  Label     123.456" from the printed report. */
function amount(out: string, label: string): string {
  const m = out.match(
    new RegExp(
      `^\\s+${label.replace(/[()&]/g, '\\$&')}\\s+(-?\\d+\\.\\d{3})$`,
      'm',
    ),
  );
  if (!m) throw new Error(`"${label}" not found in output`);
  return m[1];
}

describe('npm run seed:demo', () => {
  let first: { code: number | null; out: string };

  beforeAll(() => {
    expect(run('npx', ['prisma', 'migrate', 'deploy']).code).toBe(0);
    expect(run('npx', ['prisma', 'db', 'seed']).code).toBe(0);
    first = run('npm', ['run', 'seed:demo']);
  }, 300_000);

  afterAll(async () => {
    const prisma = new PrismaClient({ datasourceUrl: TEST_DATABASE_URL });
    await prisma.$executeRawUnsafe(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    await prisma.$disconnect();
  });

  it('refuses to run when NODE_ENV=production', () => {
    const r = run('npm', ['run', 'seed:demo'], { NODE_ENV: 'production' });
    expect(r.code).not.toBe(0);
    expect(r.out).toContain('refuses to run when NODE_ENV=production');
  });

  it('seeds through the services and every journal entry is balanced', () => {
    expect(first.code).toBe(0);
    expect(first.out).toMatch(/unbalanced entries: 0/);
    const m = first.out.match(/debits (\S+) = credits (\S+),/);
    expect(m?.[1]).toBe(m?.[2]);
  });

  it('counts nothing twice: cash = openings + net result - money still held + money still owed to members', () => {
    const openings = 4500 + 1800 + 350; // integers only, for readability; compared as exact strings below
    const net = amount(first.out, 'NET RESULT (SURPLUS)');
    const held = amount(first.out, 'Member-held funds (separate)');
    const owed = amount(first.out, 'Owed to members (separate)');
    const advances = amount(first.out, 'Member advances (separate)');
    const toMillimes = (s: string) => BigInt(s.replace('.', ''));
    const expected =
      BigInt(openings) * 1000n +
      toMillimes(net) -
      toMillimes(held) -
      toMillimes(advances) +
      toMillimes(owed);
    expect(toMillimes(amount(first.out, 'Treasury total'))).toBe(expected);
  });

  it('refuses a second run instead of duplicating data', () => {
    const r = run('npm', ['run', 'seed:demo']);
    expect(r.code).toBe(1);
    expect(r.out).toContain('Demo data already present');
  }, 120_000);

  it('--if-missing exits OK without duplicating data (Docker restarts)', async () => {
    const r = run('npm', ['run', 'seed:demo', '--', '--if-missing']);
    expect(r.code).toBe(0);
    expect(r.out).toContain('Demo data already present, nothing to do.');
    const prisma = new PrismaClient({ datasourceUrl: url });
    try {
      expect(
        await prisma.user.count({ where: { email: 'vp.demo@finbardo.local' } }),
      ).toBe(1);
    } finally {
      await prisma.$disconnect();
    }
  }, 120_000);
});
