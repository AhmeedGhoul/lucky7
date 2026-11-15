import { BadRequestException, ConflictException } from '@nestjs/common';

/** Error code the phone uses to tell a conflict apart from other 409s (V29). */
export const STALE_VERSION = 'STALE_VERSION';

/**
 * V29: an edit sent with `If-Match: <updatedAt>` was based on an older version of the record:
 * someone changed it on the server in the meantime. The server wins; the phone shows both
 * versions and the user decides.
 */
export class StaleVersionException extends ConflictException {
  constructor(what = 'record') {
    super({
      message: `This ${what} was changed by someone else since you opened it; review the latest version`,
      code: STALE_VERSION,
    });
  }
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

/** Throws when the record's current version is not the one the edit was based on. */
export function assertVersion(
  current: Date,
  expected: Date | undefined,
  what?: string,
): void {
  if (expected && current.getTime() !== expected.getTime()) {
    throw new StaleVersionException(what);
  }
}
