/**
 * Creates an app user from the command line (e.g. the very first VP Finance account).
 *
 *   npm run user:create -- --email vp@example.org --name "Jane Doe" --role VP_FINANCE
 *
 * The password is asked at a hidden prompt, so it never appears in shell history.
 */
import { PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import { createInterface } from 'node:readline';
import { parseArgs } from 'node:util';

const MIN_PASSWORD_LENGTH = 12;

function askHidden(question: string): Promise<string> {
  return new Promise((resolve) => {
    const rl = createInterface({
      input: process.stdin,
      output: process.stdout,
      terminal: true,
    });
    const output = rl as unknown as { _writeToOutput: (s: string) => void };
    process.stdout.write(question);
    output._writeToOutput = () => undefined; // don't echo typed characters
    rl.question('', (answer) => {
      rl.close();
      process.stdout.write('\n');
      resolve(answer);
    });
  });
}

async function main(): Promise<void> {
  const { values } = parseArgs({
    options: {
      email: { type: 'string' },
      name: { type: 'string' },
      role: { type: 'string' },
    },
  });
  const email = values.email?.trim().toLowerCase();
  const fullName = values.name?.trim();
  const role = values.role as Role | undefined;
  if (!email || !fullName || !role || !Object.values(Role).includes(role)) {
    throw new Error(
      `Usage: npm run user:create -- --email <email> --name "<full name>" --role <${Object.values(Role).join('|')}>`,
    );
  }

  const password = await askHidden('Password: ');
  if (password.length < MIN_PASSWORD_LENGTH) {
    throw new Error(
      `Password must be at least ${MIN_PASSWORD_LENGTH} characters`,
    );
  }
  if ((await askHidden('Repeat password: ')) !== password) {
    throw new Error('Passwords do not match');
  }

  const prisma = new PrismaClient();
  try {
    const user = await prisma.user.create({
      data: {
        email,
        fullName,
        role,
        passwordHash: await bcrypt.hash(password, 12),
      },
    });
    await prisma.auditLog.create({
      data: {
        action: 'user.created',
        entityType: 'User',
        entityId: user.id,
        after: { email, fullName, role },
        source: 'SYSTEM',
      },
    });
    console.log(`Created ${role} user ${email} (${user.id})`);
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((err: unknown) => {
  console.error(err instanceof Error ? err.message : err);
  process.exitCode = 1;
});
