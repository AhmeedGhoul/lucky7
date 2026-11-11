/**
 * Creates the first VP Finance account from environment variables, ONLY when the users
 * table is empty. Used by the Docker entrypoint (run-only test setup), so a fresh install
 * can log in without the interactive `npm run user:create`.
 *
 *   FIRST_VP_EMAIL, FIRST_VP_NAME, FIRST_VP_PASSWORD   (see backend/.env.example)
 *
 *   npm run user:bootstrap
 *
 * - users already exist  -> does nothing (safe on every start)
 * - variables missing    -> does nothing, prints how to create a user
 * - placeholder or short password -> fails with a clear message
 */
import { PrismaClient, Role } from '@prisma/client';
import { createUser, MIN_PASSWORD_LENGTH } from './lib/create-user';

/** The literal value shipped in .env.example; refused so nobody runs with it. */
export const PLACEHOLDER_PASSWORD = 'CHANGE-ME-at-least-12-chars';

export type BootstrapResult =
  { kind: 'created'; email: string } | { kind: 'skipped'; reason: string };

export interface FirstVpConfig {
  email?: string;
  fullName?: string;
  password?: string;
}

export async function bootstrapFirstVp(
  prisma: PrismaClient,
  cfg: FirstVpConfig,
): Promise<BootstrapResult> {
  const users = await prisma.user.count();
  if (users > 0) {
    return { kind: 'skipped', reason: `${users} user(s) already exist` };
  }
  const email = cfg.email?.trim();
  const fullName = cfg.fullName?.trim();
  const password = cfg.password ?? '';
  if (!email || !fullName || !password) {
    return {
      kind: 'skipped',
      reason:
        'FIRST_VP_EMAIL, FIRST_VP_NAME and FIRST_VP_PASSWORD are not all set ' +
        '(set them in backend/.env, or create a user with `npm run user:create`)',
    };
  }
  if (password === PLACEHOLDER_PASSWORD) {
    throw new Error(
      'FIRST_VP_PASSWORD still has the example value. Choose your own password in backend/.env.',
    );
  }
  if (password.length < MIN_PASSWORD_LENGTH) {
    throw new Error(
      `FIRST_VP_PASSWORD must be at least ${MIN_PASSWORD_LENGTH} characters.`,
    );
  }
  const user = await createUser(prisma, {
    email,
    fullName,
    role: Role.VP_FINANCE,
    password,
  });
  return { kind: 'created', email: user.email };
}

async function main(): Promise<void> {
  const prisma = new PrismaClient();
  try {
    const r = await bootstrapFirstVp(prisma, {
      email: process.env.FIRST_VP_EMAIL,
      fullName: process.env.FIRST_VP_NAME,
      password: process.env.FIRST_VP_PASSWORD,
    });
    console.log(
      r.kind === 'created'
        ? `First VP Finance account created: ${r.email}`
        : `First VP account not created: ${r.reason}`,
    );
  } finally {
    await prisma.$disconnect();
  }
}

if (require.main === module) {
  main().catch((err: unknown) => {
    console.error(err instanceof Error ? err.message : err);
    process.exitCode = 1;
  });
}
