import { addDays, isValidDateOnly, periodRange, todayIn } from './dates';

describe('dates', () => {
  it('"today" follows Tunis time, not UTC', () => {
    // 23:30 UTC on Nov 4 is already 00:30 on Nov 5 in Tunis (UTC+1).
    expect(todayIn(new Date('2026-11-04T23:30:00Z'))).toBe('2026-11-05');
    expect(todayIn(new Date('2026-11-04T22:59:00Z'))).toBe('2026-11-04');
  });

  it('validates real calendar dates only', () => {
    expect(isValidDateOnly('2026-11-04')).toBe(true);
    expect(isValidDateOnly('2026-02-30')).toBe(false);
    expect(isValidDateOnly('2026-13-01')).toBe(false);
    expect(isValidDateOnly('04/11/2026')).toBe(false);
  });

  it('adds days across month ends', () => {
    expect(addDays('2026-10-31', 1)).toBe('2026-11-01');
    expect(addDays('2026-03-01', -1)).toBe('2026-02-28');
  });

  describe('periodRange (Wednesday 2026-11-04)', () => {
    const now = new Date('2026-11-04T10:00:00Z');

    it('today / yesterday', () => {
      expect(periodRange('today', now)).toEqual({
        from: '2026-11-04',
        to: '2026-11-04',
      });
      expect(periodRange('yesterday', now)).toEqual({
        from: '2026-11-03',
        to: '2026-11-03',
      });
    });

    it('this week runs Monday to Sunday', () => {
      expect(periodRange('this_week', now)).toEqual({
        from: '2026-11-02',
        to: '2026-11-08',
      });
      // On a Sunday, the week still started the Monday before.
      expect(
        periodRange('this_week', new Date('2026-11-08T10:00:00Z')),
      ).toEqual({
        from: '2026-11-02',
        to: '2026-11-08',
      });
    });

    it('this month covers the whole calendar month', () => {
      expect(periodRange('this_month', now)).toEqual({
        from: '2026-11-01',
        to: '2026-11-30',
      });
      expect(
        periodRange('this_month', new Date('2028-02-10T10:00:00Z')),
      ).toEqual({
        from: '2028-02-01',
        to: '2028-02-29', // leap year
      });
    });
  });
});
