import { HttpStatus } from '@nestjs/common';
import { Prisma } from '@prisma/client';

/**
 * True when `e` is a unique-constraint violation (Prisma P2002) on the given index.
 * Prisma reports `meta.target` as the index name (raw-SQL / partial indexes) or as the list of columns,
 * so both forms are accepted: pass the index name and, optionally, the columns.
 */
export function isUniqueViolation(
  e: unknown,
  index: string,
  columns?: string[],
): boolean {
  if (!(e instanceof Prisma.PrismaClientKnownRequestError)) return false;
  if (e.code !== 'P2002') return false;
  const target = (e.meta as { target?: unknown } | undefined)?.target;
  if (typeof target === 'string') return target === index;
  if (Array.isArray(target) && columns) {
    return (
      target.length === columns.length &&
      columns.every((c) => target.includes(c))
    );
  }
  return false;
}

export interface MappedDbError {
  status: HttpStatus;
  message: string;
}

/** SQLSTATE codes raised by our own DB constraints and triggers (see prisma/migrations). */
const CHECK_VIOLATION = '23514';
const RESTRICT_VIOLATION = '23001';

/**
 * Maps known Prisma / Postgres errors to a client error. Returns null for anything else (a real 500).
 * Trigger messages are written by us (e.g. "Journal entry ... is unbalanced"), so they are safe to return.
 */
export function mapDbError(e: unknown): MappedDbError | null {
  if (e instanceof Prisma.PrismaClientKnownRequestError) {
    switch (e.code) {
      case 'P2002':
        return {
          status: HttpStatus.CONFLICT,
          message: 'A record with these values already exists',
        };
      case 'P2003':
        return {
          status: HttpStatus.BAD_REQUEST,
          message: 'A referenced record does not exist',
        };
      case 'P2025':
        return { status: HttpStatus.NOT_FOUND, message: 'Record not found' };
      case 'P2004':
      case 'P2010': {
        // Raw query / constraint failures carry the SQLSTATE in meta.code.
        const meta = e.meta as
          { code?: unknown; message?: unknown } | undefined;
        const sqlState = typeof meta?.code === 'string' ? meta.code : undefined;
        const dbMessage =
          typeof meta?.message === 'string' ? meta.message : undefined;
        return fromSqlState(
          sqlState ?? sqlStateIn(e.message),
          dbMessage ?? e.message,
        );
      }
      default:
        return null;
    }
  }
  if (e instanceof Prisma.PrismaClientUnknownRequestError) {
    // Errors Prisma doesn't classify (e.g. a trigger's RAISE EXCEPTION) only carry the details in the text.
    return fromSqlState(sqlStateIn(e.message), e.message);
  }
  return null;
}

function fromSqlState(
  sqlState: string | undefined,
  text: string,
): MappedDbError | null {
  if (sqlState === CHECK_VIOLATION) {
    return {
      status: HttpStatus.BAD_REQUEST,
      message: dbMessageIn(text) ?? 'The data breaks a ledger rule',
    };
  }
  if (sqlState === RESTRICT_VIOLATION) {
    return {
      status: HttpStatus.CONFLICT,
      message: 'Posted ledger rows are immutable; post a reversal instead',
    };
  }
  return null;
}

/** Finds `code: "23514"` (Prisma's ConnectorError text) or a bare SQLSTATE mention. */
function sqlStateIn(text: string): string | undefined {
  const m =
    /code:\s*"(\d{5}|[0-9A-Z]{5})"/.exec(text) ??
    /SQLSTATE\s*[:=]?\s*"?([0-9A-Z]{5})/i.exec(text);
  return m?.[1];
}

/** Extracts the DB message from Prisma's text (`message: "..."`), or uses short plain text as-is. */
function dbMessageIn(text: string): string | undefined {
  const m = /message:\s*"((?:[^"\\]|\\.)*)"/.exec(text);
  if (m) return m[1].replace(/\\"/g, '"');
  const plain = text.trim();
  return plain && !plain.includes('\n') && plain.length <= 300
    ? plain
    : undefined;
}
