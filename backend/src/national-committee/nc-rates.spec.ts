import { Prisma } from '@prisma/client';
import { APPENDIX_A_ACCOUNTS } from '../chart-of-accounts/chart-of-accounts.data';
import { allocatePayment } from './nc-allocation';
import {
  addMonths,
  calculateMonth,
  CountedParticipant,
  defaultDueDate,
  isOverdue,
  NC_ACCOUNT_BY_COMPONENT,
  ncStatus,
  rateFor,
} from './nc-rates';

const D = (v: string) => new Prisma.Decimal(v);
const p = (
  category: CountedParticipant['category'],
  duration: CountedParticipant['duration'] = null,
): CountedParticipant => ({ category, duration });

describe('National Committee rates (spec §8)', () => {
  it('spec rates: fixed 798.18, oGV 67, oGT 80/90/100, iGV 50, iGTa/iGTe 35', () => {
    const day = '2026-11-01';
    expect(rateFor('FIXED', null, day)?.toFixed(3)).toBe('798.180');
    expect(rateFor('OGV', 'LONG', day)?.toFixed(3)).toBe('67.000');
    expect(rateFor('OGTA', 'SHORT', day)?.toFixed(3)).toBe('80.000');
    expect(rateFor('OGTE', 'MID', day)?.toFixed(3)).toBe('90.000');
    expect(rateFor('OGTE', 'LONG', day)?.toFixed(3)).toBe('100.000');
    expect(rateFor('IGV', null, day)?.toFixed(3)).toBe('50.000');
    // A4: flat 35 for every duration, never the 250/320/350 participant fee.
    for (const d of ['SHORT', 'MID', 'LONG'] as const) {
      expect(rateFor('IGTA', d, day)?.toFixed(3)).toBe('35.000');
      expect(rateFor('IGTE', d, day)?.toFixed(3)).toBe('35.000');
    }
  });

  it('an oGT without a duration cannot be priced; nothing before the rates start', () => {
    expect(rateFor('OGTA', null, '2026-11-01')).toBeNull();
    expect(rateFor('FIXED', null, '2025-12-01')).toBeNull();
  });

  it('Appendix B: the illustrative total is 1,447.18 TND', () => {
    const calc = calculateMonth(
      [
        p('OGV'),
        p('OGV'),
        p('OGTA', 'SHORT'),
        p('OGTE', 'MID'),
        p('OGTE', 'MID'),
        p('IGV'),
        p('IGV'),
        p('IGV'),
        p('IGTA', 'LONG'),
        p('IGTA', 'SHORT'),
        p('IGTE', 'MID'),
      ],
      '2026-11-01',
    );
    expect(calc.total.toFixed(3)).toBe('1447.180');
    expect(
      calc.lines.map(
        (l) =>
          `${l.component} ${l.duration ?? '-'} ${l.count}×${l.rate.toFixed(0)}`,
      ),
    ).toEqual([
      'FIXED - 1×798',
      'OGV - 2×67',
      'OGTA SHORT 1×80',
      'OGTE MID 2×90',
      'IGV - 3×50',
      'IGTA - 2×35',
      'IGTE - 1×35',
    ]);
  });

  it('the fixed component appears once even with no participant; unknowns are counted apart', () => {
    const calc = calculateMonth([p(null), p('OGTA', null)], '2026-11-01');
    expect(calc.total.toFixed(3)).toBe('798.180');
    expect(calc.lines).toHaveLength(1);
    expect(calc.unpriced).toBe(2);
  });

  it('A1: every component posts to an existing Appendix A account', () => {
    const names = new Set(APPENDIX_A_ACCOUNTS.map(([name]) => name));
    for (const name of Object.values(NC_ACCOUNT_BY_COMPONENT))
      expect(names.has(name)).toBe(true);
  });

  it('months, default pay-by date, status and lateness', () => {
    expect(addMonths('2026-12', 1)).toBe('2027-01');
    expect(addMonths('2026-01', -1)).toBe('2025-12');
    expect(defaultDueDate('2026-10')).toBe('2026-11-30');
    expect(defaultDueDate('2026-12')).toBe('2027-01-31');
    expect(defaultDueDate('2027-01')).toBe('2027-02-28');
    expect(ncStatus(false, D('798.18'), D('0'))).toBe('NOT_CALCULATED');
    expect(ncStatus(true, D('798.18'), D('0'))).toBe('UNPAID');
    expect(ncStatus(true, D('798.18'), D('100'))).toBe('PARTIAL');
    expect(ncStatus(true, D('798.18'), D('798.18'))).toBe('PAID');
    expect(isOverdue('PARTIAL', '2026-11-30', '2026-12-01')).toBe(true);
    expect(isOverdue('PARTIAL', '2026-11-30', '2026-11-30')).toBe(false);
    expect(isOverdue('PAID', '2026-11-30', '2026-12-01')).toBe(false);
  });
});

describe('splitting a payment over the month accounts (A1)', () => {
  const accounts = [
    { accountId: 'fixed', due: D('798.18'), paid: D('0') },
    { accountId: 'ogv', due: D('134'), paid: D('0') },
  ];

  it('a part payment pays the fixed component first; the parts add up to the payment', () => {
    const parts = allocatePayment(D('900'), accounts);
    expect(parts.map((x) => [x.accountId, x.amount.toFixed(3)])).toEqual([
      ['fixed', '798.180'],
      ['ogv', '101.820'],
    ]);
  });

  it('uses what each account really received (after a reversal)', () => {
    const parts = allocatePayment(D('200'), [
      { accountId: 'fixed', due: D('798.18'), paid: D('700') },
      { accountId: 'ogv', due: D('134'), paid: D('0') },
    ]);
    expect(parts.map((x) => [x.accountId, x.amount.toFixed(3)])).toEqual([
      ['fixed', '98.180'],
      ['ogv', '101.820'],
    ]);
  });

  it('a recalculated month whose accounts are all paid: the rest goes to the fixed account', () => {
    const parts = allocatePayment(D('10'), [
      { accountId: 'fixed', due: D('798.18'), paid: D('798.18') },
      { accountId: 'ogv', due: D('0'), paid: D('50') },
    ]);
    expect(parts.map((x) => [x.accountId, x.amount.toFixed(3)])).toEqual([
      ['fixed', '10.000'],
    ]);
  });
});
