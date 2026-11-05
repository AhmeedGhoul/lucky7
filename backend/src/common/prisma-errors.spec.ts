import { HttpStatus } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { isUniqueViolation, mapDbError } from './prisma-errors';

const known = (code: string, meta?: Record<string, unknown>) =>
  new Prisma.PrismaClientKnownRequestError('db error', {
    code,
    clientVersion: 'test',
    meta,
  });
const unknown = (message: string) =>
  new Prisma.PrismaClientUnknownRequestError(message, {
    clientVersion: 'test',
  });

describe('isUniqueViolation', () => {
  it('matches the index name', () => {
    expect(
      isUniqueViolation(known('P2002', { target: 'idx_a' }), 'idx_a'),
    ).toBe(true);
  });
  it('rejects another index', () => {
    expect(
      isUniqueViolation(known('P2002', { target: 'idx_b' }), 'idx_a'),
    ).toBe(false);
  });
  it('matches the column list when given', () => {
    const e = known('P2002', { target: ['sourceId', 'sourceType'] });
    expect(isUniqueViolation(e, 'idx', ['sourceType', 'sourceId'])).toBe(true);
    expect(isUniqueViolation(e, 'idx', ['sourceType'])).toBe(false);
    expect(isUniqueViolation(e, 'idx')).toBe(false);
  });
  it('ignores other codes and non-Prisma errors', () => {
    expect(isUniqueViolation(known('P2003', { target: 'idx' }), 'idx')).toBe(
      false,
    );
    expect(isUniqueViolation(new Error('x'), 'idx')).toBe(false);
  });
});

describe('mapDbError', () => {
  it('P2002 -> 409', () => {
    expect(mapDbError(known('P2002'))).toEqual({
      status: HttpStatus.CONFLICT,
      message: 'A record with these values already exists',
    });
  });
  it('P2003 -> 400', () => {
    expect(mapDbError(known('P2003'))?.status).toBe(HttpStatus.BAD_REQUEST);
  });
  it('P2025 -> 404', () => {
    expect(mapDbError(known('P2025'))?.status).toBe(HttpStatus.NOT_FOUND);
  });
  it('trigger check_violation (23514) -> 400 with the trigger message', () => {
    const e = unknown(
      'Error occurred during query execution:\nConnectorError(ConnectorError { user_facing_error: None, kind: QueryError(PostgresError { code: "23514", message: "Journal entry 1 is unbalanced: debits 10.000 <> credits 9.000", severity: "ERROR", detail: None }) })',
    );
    expect(mapDbError(e)).toEqual({
      status: HttpStatus.BAD_REQUEST,
      message: 'Journal entry 1 is unbalanced: debits 10.000 <> credits 9.000',
    });
  });
  it('raw query check_violation (P2010 meta.code) -> 400', () => {
    const e = known('P2010', {
      code: '23514',
      message: 'Account "X" is not postable',
    });
    expect(mapDbError(e)).toEqual({
      status: HttpStatus.BAD_REQUEST,
      message: 'Account "X" is not postable',
    });
  });
  it('immutable ledger trigger (23001) -> 409', () => {
    const e = unknown('PostgresError { code: "23001", message: "immutable" }');
    expect(mapDbError(e)?.status).toBe(HttpStatus.CONFLICT);
  });
  it('anything else -> null (stays a 500)', () => {
    expect(mapDbError(new Error('boom'))).toBeNull();
    expect(mapDbError(known('P1001'))).toBeNull();
    expect(mapDbError(unknown('PostgresError { code: "42P01" }'))).toBeNull();
  });
});
