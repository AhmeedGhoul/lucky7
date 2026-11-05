import { lastMonths, staleUntil } from './dashboard-summary';

describe('lastMonths', () => {
  it('returns six months ending with the current one, oldest first', () => {
    expect(lastMonths('2026-11-06', 6)).toEqual([
      '2026-06',
      '2026-07',
      '2026-08',
      '2026-09',
      '2026-10',
      '2026-11',
    ]);
  });

  it('crosses a year boundary', () => {
    expect(lastMonths('2027-02-28', 6)).toEqual([
      '2026-09',
      '2026-10',
      '2026-11',
      '2026-12',
      '2027-01',
      '2027-02',
    ]);
  });

  it('handles a single month', () => {
    expect(lastMonths('2026-01-01', 1)).toEqual(['2026-01']);
  });
});

describe('staleUntil', () => {
  it('is 8 days back: exactly 7 days old is not stale yet', () => {
    expect(staleUntil('2026-11-08')).toBe('2026-10-31');
  });

  it('crosses month and year boundaries', () => {
    expect(staleUntil('2027-01-03')).toBe('2026-12-26');
  });
});
