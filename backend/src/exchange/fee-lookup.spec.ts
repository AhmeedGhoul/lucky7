import { Prisma } from '@prisma/client';
import { FeeRateRow, pickFeeRate, SEED_FEE_RATES } from './fee-lookup';
import { REVENUE_ACCOUNT_BY_CATEGORY } from './revenue-mapping';
import { APPENDIX_A_ACCOUNTS } from '../chart-of-accounts/chart-of-accounts.data';

const rate = (
  id: string,
  amount: string,
  effectiveFrom: string,
): FeeRateRow => ({
  id,
  category: 'IGTA',
  duration: 'SHORT',
  amount: new Prisma.Decimal(amount),
  effectiveFrom: new Date(`${effectiveFrom}T00:00:00Z`),
});

describe('fee table (A3)', () => {
  it('V8: seeds the VP defaults, and nothing for iGV', () => {
    expect(
      SEED_FEE_RATES.map((r) => `${r.category} ${r.duration} ${r.amount}`),
    ).toEqual([
      'OGV SHORT 200.000',
      'OGV MID 200.000',
      'OGV LONG 200.000',
      'OGTA SHORT 230.000',
      'OGTA MID 250.000',
      'OGTA LONG 280.000',
      'OGTE SHORT 230.000',
      'OGTE MID 250.000',
      'OGTE LONG 280.000',
      'IGTA SHORT 250.000',
      'IGTA MID 280.000',
      'IGTA LONG 320.000',
      'IGTE SHORT 250.000',
      'IGTE MID 280.000',
      'IGTE LONG 320.000',
    ]);
    expect(SEED_FEE_RATES.every((r) => r.effectiveFrom === '2026-01-01')).toBe(
      true,
    );
  });

  it('picks the latest rate in force on the reference date', () => {
    const rates = [
      rate('old', '250', '2026-01-01'),
      rate('new', '300', '2027-01-01'),
    ];
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2026-12-31T22:59:00Z'))?.id,
    ).toBe('old');
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2027-01-01T12:00:00Z'))?.id,
    ).toBe('new');
  });

  it('A31: uses the Tunis calendar day of the GIS timestamp, not the UTC day', () => {
    const rates = [
      rate('old', '250', '2026-01-01'),
      rate('new', '300', '2027-01-01'),
    ];
    // 23:30 UTC on 31 Dec is already 00:30 on 1 Jan in Tunis (UTC+1).
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2026-12-31T23:30:00Z'))?.id,
    ).toBe('new');
  });

  it('returns null (to be set) when no rate exists, before the first rate, or data is unknown', () => {
    const rates = [rate('r', '250', '2026-01-01')];
    expect(
      pickFeeRate(rates, 'IGV', 'SHORT', new Date('2026-06-01')),
    ).toBeNull();
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2025-06-01')),
    ).toBeNull();
    expect(pickFeeRate(rates, 'IGTA', null, new Date('2026-06-01'))).toBeNull();
    expect(
      pickFeeRate(rates, null, 'SHORT', new Date('2026-06-01')),
    ).toBeNull();
    expect(pickFeeRate(rates, 'IGTA', 'SHORT', null)).toBeNull();
  });
});

describe('A2 revenue mapping', () => {
  it('incoming -> Partner Fee, outgoing -> Program Fee, all real accounts', () => {
    const names = new Set(APPENDIX_A_ACCOUNTS.map((r) => r[0]));
    for (const [category, name] of Object.entries(
      REVENUE_ACCOUNT_BY_CATEGORY,
    )) {
      expect(names.has(name)).toBe(true);
      expect(name).toMatch(
        category.startsWith('I') ? /Partner Fee$/ : /Program Fee$/,
      );
    }
  });
});
