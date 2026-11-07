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
  it('seeds iGTa/iGTe Short 250, Mid 320, Long 350 and nothing else', () => {
    expect(
      SEED_FEE_RATES.map((r) => `${r.category} ${r.duration} ${r.amount}`),
    ).toEqual([
      'IGTA SHORT 250.000',
      'IGTA MID 320.000',
      'IGTA LONG 350.000',
      'IGTE SHORT 250.000',
      'IGTE MID 320.000',
      'IGTE LONG 350.000',
    ]);
  });

  it('picks the latest rate in force on the reference date', () => {
    const rates = [
      rate('old', '250', '2026-01-01'),
      rate('new', '300', '2027-01-01'),
    ];
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2026-12-31T23:00:00Z'))?.id,
    ).toBe('old');
    expect(
      pickFeeRate(rates, 'IGTA', 'SHORT', new Date('2027-01-01T00:00:00Z'))?.id,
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
