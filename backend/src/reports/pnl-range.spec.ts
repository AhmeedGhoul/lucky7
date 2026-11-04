import { BadRequestException } from '@nestjs/common';
import { resolvePnlRange } from './pnl-range';

const now = new Date('2026-11-04T10:00:00Z');

describe('resolvePnlRange', () => {
  it('defaults to this month in Tunis time', () => {
    expect(resolvePnlRange({}, now)).toEqual({
      from: '2026-11-01',
      to: '2026-11-30',
      label: 'November 2026',
    });
    // 23:30 UTC on Nov 30 is already December in Tunis.
    expect(resolvePnlRange({}, new Date('2026-11-30T23:30:00Z')).from).toBe(
      '2026-12-01',
    );
  });

  it('month: correct last day, including February in leap years', () => {
    expect(resolvePnlRange({ period: 'month', month: '2026-02' }, now).to).toBe(
      '2026-02-28',
    );
    expect(resolvePnlRange({ period: 'month', month: '2028-02' }, now).to).toBe(
      '2028-02-29',
    );
    expect(resolvePnlRange({ period: 'month', month: '2026-12' }, now)).toEqual(
      {
        from: '2026-12-01',
        to: '2026-12-31',
        label: 'December 2026',
      },
    );
  });

  it('year', () => {
    expect(resolvePnlRange({ period: 'year', year: '2027' }, now)).toEqual({
      from: '2027-01-01',
      to: '2027-12-31',
      label: '2027',
    });
    expect(resolvePnlRange({ period: 'year' }, now).label).toBe('2026');
  });

  it('semester uses the configured dates', () => {
    const s = {
      label: 'S1 2026/27',
      startDate: new Date('2026-09-01T00:00:00Z'),
      endDate: new Date('2027-01-31T00:00:00Z'),
    };
    expect(
      resolvePnlRange({ period: 'semester', semesterId: 'x' }, now, s),
    ).toEqual({
      from: '2026-09-01',
      to: '2027-01-31',
      label: 'S1 2026/27',
    });
  });

  it('custom needs both dates in order', () => {
    expect(
      resolvePnlRange(
        { period: 'custom', dateFrom: '2026-01-15', dateTo: '2026-03-15' },
        now,
      ).label,
    ).toBe('2026-01-15 – 2026-03-15');
    expect(() =>
      resolvePnlRange({ period: 'custom', dateFrom: '2026-01-15' }, now),
    ).toThrow(BadRequestException);
    expect(() =>
      resolvePnlRange(
        { period: 'custom', dateFrom: '2026-03-01', dateTo: '2026-01-01' },
        now,
      ),
    ).toThrow(/on or before/);
  });

  it('rejects invalid values and mixed parameters', () => {
    expect(() =>
      resolvePnlRange({ period: 'month', month: '2026-13' }, now),
    ).toThrow(/YYYY-MM/);
    expect(() => resolvePnlRange({ period: 'year', year: '26' }, now)).toThrow(
      /YYYY/,
    );
    expect(() => resolvePnlRange({ period: 'semester' }, now)).toThrow(
      /needs semesterId/,
    );
    expect(() =>
      resolvePnlRange({ period: 'semester', semesterId: 'missing' }, now),
    ).toThrow(/does not exist/);
    expect(() =>
      resolvePnlRange({ period: 'month', month: '2026-01', year: '2026' }, now),
    ).toThrow(/does not use: year/);
  });
});
