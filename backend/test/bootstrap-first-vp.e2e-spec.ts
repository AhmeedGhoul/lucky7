import { PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import { spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import {
  bootstrapFirstVp,
  PLACEHOLDER_PASSWORD,
} from '../prisma/bootstrap-first-vp';
import { TEST_DATABASE_URL } from './test-env';

/**
 * First-VP bootstrap used by the Docker entrypoint. Runs against a throwaway schema, with
 * test-only credentials passed as arguments (never read from the real .env).
 */
const schema = `boot_${randomUUID().replace(/-/g, '').slice(0, 12)}`;
const url = TEST_DATABASE_URL.replace(/schema=[^&]+/, `schema=${schema}`);
const cfg = {
  email: '  First.VP@Example.test ',
  fullName: 'First VP',
  password: 'a-test-only-password-123',
};

describe('bootstrapFirstVp', () => {
  let prisma: PrismaClient;

  beforeAll(() => {
    const r = spawnSync('npx', ['prisma', 'migrate', 'deploy'], {
      cwd: `${__dirname}/..`,
      env: { ...process.env, DATABASE_URL: url },
      encoding: 'utf8',
    });
    expect(r.status).toBe(0);
    prisma = new PrismaClient({ datasourceUrl: url });
  }, 120_000);

  afterAll(async () => {
    await prisma.$executeRawUnsafe(`DROP SCHEMA IF EXISTS "${schema}" CASCADE`);
    await prisma.$disconnect();
  });

  it('skips when the variables are missing', async () => {
    const r = await bootstrapFirstVp(prisma, { email: cfg.email });
    expect(r.kind).toBe('skipped');
    expect(await prisma.user.count()).toBe(0);
  });

  it('refuses the placeholder password from .env.example', async () => {
    await expect(
      bootstrapFirstVp(prisma, { ...cfg, password: PLACEHOLDER_PASSWORD }),
    ).rejects.toThrow(/example value/);
    expect(await prisma.user.count()).toBe(0);
  });

  it('refuses a short password', async () => {
    await expect(
      bootstrapFirstVp(prisma, { ...cfg, password: 'short' }),
    ).rejects.toThrow(/at least 12/);
  });

  it('creates a VP Finance with a hashed password and an audit row', async () => {
    const r = await bootstrapFirstVp(prisma, cfg);
    expect(r).toEqual({ kind: 'created', email: 'first.vp@example.test' });
    const user = await prisma.user.findUniqueOrThrow({
      where: { email: 'first.vp@example.test' },
    });
    expect(user.role).toBe(Role.VP_FINANCE);
    expect(user.passwordHash).not.toContain(cfg.password);
    expect(await bcrypt.compare(cfg.password, user.passwordHash)).toBe(true);
    const audit = await prisma.auditLog.findMany({
      where: { entityId: user.id, action: 'user.created' },
    });
    expect(audit).toHaveLength(1);
    expect(audit[0].source).toBe('SYSTEM');
    expect(JSON.stringify(audit[0].after)).not.toContain(cfg.password);
  });

  it('does nothing once any user exists (safe on every start)', async () => {
    const r = await bootstrapFirstVp(prisma, {
      ...cfg,
      email: 'other@example.test',
    });
    expect(r.kind).toBe('skipped');
    expect(await prisma.user.count()).toBe(1);
  });
});
