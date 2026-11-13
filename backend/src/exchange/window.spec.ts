import {
  firstOfMonth,
  maxObserved,
  monthWindow,
  nextWatermark,
  syncWindow,
} from './window';

describe('sync window (gap analysis §5 step 2)', () => {
  it('first run starts on the 1st of the current month in Tunisia', () => {
    expect(syncWindow(null, new Date('2026-11-07T10:00:00Z'))).toEqual({
      from: '2026-11-01',
      to: '2026-11-08',
    });
  });

  it('uses the Tunis date, not UTC, at a month boundary', () => {
    // 23:30 UTC on Nov 30 is already Dec 1 in Tunis (UTC+1).
    expect(firstOfMonth(new Date('2026-11-30T23:30:00Z'))).toBe('2026-12-01');
  });

  it('later runs start 48h before the watermark', () => {
    const w = syncWindow(
      new Date('2026-11-05T15:30:00Z'),
      new Date('2026-11-07T10:00:00Z'),
    );
    expect(w).toEqual({ from: '2026-11-03', to: '2026-11-08' });
  });

  it('the overlap is configurable', () => {
    const w = syncWindow(
      new Date('2026-11-05T15:30:00Z'),
      new Date('2026-11-07T10:00:00Z'),
      24 * 10,
    );
    expect(w.from).toBe('2026-10-26');
  });

  it('the watermark is the max observed date, and never moves back', () => {
    const a = new Date('2026-11-02T00:00:00Z');
    const b = new Date('2026-11-05T00:00:00Z');
    expect(maxObserved([a, null, b])).toEqual(b);
    expect(maxObserved([])).toBeNull();
    expect(nextWatermark(null, b)).toEqual(b);
    expect(nextWatermark(b, a)).toEqual(b);
    expect(nextWatermark(a, null)).toEqual(a);
  });
});

describe('monthWindow (V13)', () => {
  it('is the month from its 1st to the 1st of the next month', () => {
    expect(monthWindow('2026-10')).toEqual({
      from: '2026-10-01',
      to: '2026-11-01',
    });
    expect(monthWindow('2026-12')).toEqual({
      from: '2026-12-01',
      to: '2027-01-01',
    });
  });

  it('refuses anything else', () => {
    for (const bad of ['2026-13', '2026-1', '26-10', 'october'])
      expect(() => monthWindow(bad)).toThrow();
  });
});
