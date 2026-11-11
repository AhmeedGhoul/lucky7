/**
 * Shared by the command-line scripts that create a user without anyone logged in
 * (`create-user.ts` and `bootstrap-first-vp.ts`): direct insert + SYSTEM audit row,
 * in one database transaction.
 */
import { AuditSource, PrismaClient, Role } from '@prisma/client';
import * as bcrypt from 'bcryptjs';

export const MIN_PASSWORD_LENGTH = 12;

export interface NewUser {
  email: string;
  fullName: string;
  role: Role;
  password: string;
}

export async function createUser(
  prisma: PrismaClient,
  input: NewUser,
): Promise<{ id: string; email: string }> {
  const email = input.email.trim().toLowerCase();
  const fullName = input.fullName.trim();
  if (input.password.length < MIN_PASSWORD_LENGTH) {
    throw new Error(
      `Password must be at least ${MIN_PASSWORD_LENGTH} characters`,
    );
  }
  const passwordHash = await bcrypt.hash(input.password, 12);
  return prisma.$transaction(async (db) => {
    const user = await db.user.create({
      data: { email, fullName, role: input.role, passwordHash },
    });
    await db.auditLog.create({
      data: {
        action: 'user.created',
        entityType: 'User',
        entityId: user.id,
        after: { email, fullName, role: input.role },
        source: AuditSource.SYSTEM,
      },
    });
    return { id: user.id, email: user.email };
  });
}
