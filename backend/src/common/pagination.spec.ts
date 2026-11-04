import { BadRequestException } from '@nestjs/common';
import {
  decodeCursor,
  encodeCursor,
  journalLineKey,
  journalLinesAfter,
  toPage,
} from './pagination';

const key = {
  date: '2026-11-05',
  createdAt: '2026-11-05T10:00:00.123Z',
  id: '00000000-0000-4000-8000-000000000001',
};

describe('cursor pagination helpers', () => {
  it('round-trips a cursor', () => {
    expect(decodeCursor(encodeCursor(key))).toEqual(key);
  });

  it.each([
    'garbage',
    encodeCursor({ ...key, id: 'not-a-uuid' }),
    encodeCursor({ ...key, date: '05/11/2026' }),
    encodeCursor({ ...key, createdAt: 'yesterday' }),
    Buffer.from('[1,2]').toString('base64url'),
  ])('rejects a bad cursor with 400 (%s)', (bad) => {
    expect(() => decodeCursor(bad)).toThrow(BadRequestException);
  });

  it('toPage: limit+1 rows means a next page, keyed on the last kept row', () => {
    const rows = [1, 2, 3];
    const page = toPage(
      rows,
      2,
      (n) => ({ ...key, id: `00000000-0000-4000-8000-00000000000${n}` }),
      (n) => n * 10,
    );
    expect(page.items).toEqual([10, 20]);
    expect(decodeCursor(page.nextCursor as string).id).toMatch(/2$/);
  });

  it('toPage: no extra row means the last page', () => {
    const page = toPage(
      [1, 2],
      2,
      () => key,
      (n) => n,
    );
    expect(page.nextCursor).toBeNull();
    expect(
      toPage(
        [],
        2,
        () => key,
        (n) => n,
      ),
    ).toEqual({
      items: [],
      nextCursor: null,
    });
  });

  it('journalLineKey keeps the millisecond timestamp, so the cursor is exact', () => {
    const k = journalLineKey({
      id: key.id,
      entry: {
        entryDate: new Date('2026-11-05T00:00:00Z'),
        createdAt: new Date(key.createdAt),
      },
    });
    expect(k).toEqual(key);
  });

  it('journalLinesAfter orders by date, then createdAt, then id', () => {
    const where = journalLinesAfter(key);
    expect(where.OR).toHaveLength(3);
    expect(JSON.stringify(where)).toContain('"gt"');
  });
});
