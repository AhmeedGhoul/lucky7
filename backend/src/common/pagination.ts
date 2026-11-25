import { BadRequestException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Type } from 'class-transformer';
import {
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export const DEFAULT_PAGE_LIMIT = 50;
export const MAX_PAGE_LIMIT = 200;

/** Query fields of every cursor-paginated list: `?limit=50&cursor=<nextCursor of the previous page>`. */
export class CursorQueryDto {
  @IsOptional()
  @IsString()
  @MaxLength(500)
  cursor?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(MAX_PAGE_LIMIT)
  limit: number = DEFAULT_PAGE_LIMIT;
}

export interface Page<T> {
  items: T[];
  /** Pass as `cursor` to get the next page; null on the last page. */
  nextCursor: string | null;
}

/**
 * Position of the last row of a page in a list ordered by (date, createdAt, id).
 * Opaque to clients: base64url JSON.
 */
export interface CursorKey {
  date: string; // YYYY-MM-DD
  createdAt: string; // ISO timestamp
  id: string;
}

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

export function encodeCursor(key: CursorKey): string {
  return Buffer.from(JSON.stringify(key)).toString('base64url');
}

export function decodeCursor(cursor: string): CursorKey {
  try {
    const v = JSON.parse(
      Buffer.from(cursor, 'base64url').toString('utf8'),
    ) as Partial<CursorKey>;
    if (
      typeof v.date === 'string' &&
      DATE_RE.test(v.date) &&
      typeof v.createdAt === 'string' &&
      !Number.isNaN(Date.parse(v.createdAt)) &&
      typeof v.id === 'string' &&
      UUID_RE.test(v.id)
    ) {
      return { date: v.date, createdAt: v.createdAt, id: v.id };
    }
  } catch {
    // fall through
  }
  throw new BadRequestException('Invalid cursor');
}

/**
 * Splits `limit + 1` fetched rows into a page: if the extra row exists there is a next page,
 * whose cursor is the key of the last row kept.
 */
export function toPage<R, T>(
  rows: R[],
  limit: number,
  keyOf: (row: R) => CursorKey,
  map: (row: R) => T,
): Page<T> {
  const kept = rows.slice(0, limit);
  return {
    items: kept.map(map),
    nextCursor:
      rows.length > limit && kept.length > 0
        ? encodeCursor(keyOf(kept[kept.length - 1]))
        : null,
  };
}

// ── Journal lines ordered by (entry.entryDate, entry.createdAt, line.id), oldest first ──

export const journalLineOrder: Prisma.JournalLineOrderByWithRelationInput[] = [
  { entry: { entryDate: 'asc' } },
  { entry: { createdAt: 'asc' } },
  { id: 'asc' },
];

function keyParts(key: CursorKey) {
  return {
    date: new Date(`${key.date}T00:00:00.000Z`),
    createdAt: new Date(key.createdAt),
    id: key.id,
  };
}

/** Lines strictly after the cursor in journalLineOrder. */
export function journalLinesAfter(
  key: CursorKey,
): Prisma.JournalLineWhereInput {
  const k = keyParts(key);
  return {
    OR: [
      { entry: { entryDate: { gt: k.date } } },
      { entry: { entryDate: k.date, createdAt: { gt: k.createdAt } } },
      {
        entry: { entryDate: k.date, createdAt: k.createdAt },
        id: { gt: k.id },
      },
    ],
  };
}

/** Newest first (V41: statements read from today backwards). */
export const journalLineOrderDesc: Prisma.JournalLineOrderByWithRelationInput[] =
  [
    { entry: { entryDate: 'desc' } },
    { entry: { createdAt: 'desc' } },
    { id: 'desc' },
  ];

/** Lines strictly before the cursor in journalLineOrder (the next page when reading newest first). */
export function journalLinesBefore(
  key: CursorKey,
): Prisma.JournalLineWhereInput {
  const k = keyParts(key);
  return {
    OR: [
      { entry: { entryDate: { lt: k.date } } },
      { entry: { entryDate: k.date, createdAt: { lt: k.createdAt } } },
      {
        entry: { entryDate: k.date, createdAt: k.createdAt },
        id: { lt: k.id },
      },
    ],
  };
}

/** Lines at or before the cursor in journalLineOrder (what earlier pages already showed). */
export function journalLinesUpTo(key: CursorKey): Prisma.JournalLineWhereInput {
  return { NOT: journalLinesAfter(key) };
}

export function journalLineKey(line: {
  id: string;
  entry: { entryDate: Date; createdAt: Date };
}): CursorKey {
  return {
    date: line.entry.entryDate.toISOString().slice(0, 10),
    createdAt: line.entry.createdAt.toISOString(),
    id: line.id,
  };
}
