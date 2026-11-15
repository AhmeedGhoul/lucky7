import { BadRequestException, ConflictException } from '@nestjs/common';
import type { PrismaClient } from '@prisma/client';

/** Error code the phone uses to tell a conflict apart from other 409s (V29). */
export const STALE_VERSION = 'STALE_VERSION';

/**
 * V29: an edit sent with `If-Match: <updatedAt>` was based on an older version of the record:
 * someone changed it on the server in the meantime. The server wins; the phone shows both
 * versions and the user decides.
 */
export class StaleVersionException extends ConflictException {
  /** [changedBy]: who saved the version the edit clashed with, and when (V31). */
  constructor(what = 'record', changedBy?: LastChange | null) {
    super({
      message: `This ${what} was changed by someone else since you opened it; review the latest version`,
      code: STALE_VERSION,
      ...(changedBy ? { conflict: changedBy } : {}),
    });
  }
}

/** The last change saved to a record: who (null for a system job) and when. */
export interface LastChange {
  changedBy: { id: string; fullName: string } | null;
  changedAt: string;
}

/**
 * V31: the latest audited change of a record, so the phone can show who it clashed with and the
 * app can tell whose decision the conflict is (another user's change: VP Finance decides).
 */
export async function lastChangeOf(
  prisma: Pick<PrismaClient, 'auditLog'>,
  entityType: string,
  entityId: string,
): Promise<LastChange | null> {
  const row = await prisma.auditLog.findFirst({
    where: { entityType, entityId },
    orderBy: { createdAt: 'desc' },
    select: {
      createdAt: true,
      actor: { select: { id: true, fullName: true } },
    },
  });
  return row
    ? { changedBy: row.actor, changedAt: row.createdAt.toISOString() }
    : null;
}

/**
 * Reads the version an edit was based on from `If-Match` (the record's `updatedAt`, as sent by the
 * API, with or without quotes). Undefined when absent: older clients keep working unchanged.
 */
export function parseIfMatch(header: string | undefined): Date | undefined {
  if (header === undefined || header.trim() === '' || header.trim() === '*') {
    return undefined;
  }
  const value = header.trim().replace(/^W\//, '').replace(/^"|"$/g, '');
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) {
    throw new BadRequestException(
      'If-Match must be the updatedAt value of the record being edited',
    );
  }
  return date;
}

/** True when the record's current version is not the one the edit was based on. */
export function isStale(current: Date, expected: Date | undefined): boolean {
  return !!expected && current.getTime() !== expected.getTime();
}

/** Throws when the record's current version is not the one the edit was based on. */
export function assertVersion(
  current: Date,
  expected: Date | undefined,
  what?: string,
): void {
  if (isStale(current, expected)) throw new StaleVersionException(what);
}
