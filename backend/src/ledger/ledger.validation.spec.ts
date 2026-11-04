import { Prisma } from '@prisma/client';
import {
  LedgerValidationError,
  normalizeAndValidateLines,
  toMoney,
} from './ledger.validation';

const A = 'account-a';
const B = 'account-b';

describe('toMoney', () => {
  it('accepts decimal strings exactly (no float rounding)', () => {
    expect(
      toMoney('0.1').plus(toMoney('0.2')).equals(new Prisma.Decimal('0.3')),
    ).toBe(true);
    expect(toMoney('798.180').toFixed(3)).toBe('798.180');
  });

  it('rejects JS numbers, garbage and more than 3 decimals', () => {
    expect(() => toMoney(100 as unknown as string)).toThrow(
      LedgerValidationError,
    );
    expect(() => toMoney('abc')).toThrow(LedgerValidationError);
    expect(() => toMoney('1.0001')).toThrow(LedgerValidationError);
  });
});

describe('normalizeAndValidateLines', () => {
  it('accepts a balanced two-line entry', () => {
    const lines = normalizeAndValidateLines([
      { accountId: A, debit: '100.000' },
      { accountId: B, credit: '100' },
    ]);
    expect(lines).toHaveLength(2);
    expect(lines[0].credit.isZero()).toBe(true);
  });

  it('rejects an unbalanced entry', () => {
    expect(() =>
      normalizeAndValidateLines([
        { accountId: A, debit: '100' },
        { accountId: B, credit: '99.999' },
      ]),
    ).toThrow(/unbalanced/);
  });

  it('rejects fewer than 2 lines', () => {
    expect(() =>
      normalizeAndValidateLines([{ accountId: A, debit: '1' }]),
    ).toThrow(/at least 2/);
  });

  it('rejects a line with both or neither side set', () => {
    expect(() =>
      normalizeAndValidateLines([
        { accountId: A, debit: '1', credit: '1' },
        { accountId: B, credit: '0' },
      ]),
    ).toThrow(/exactly one/);
  });

  it('rejects negative amounts', () => {
    expect(() =>
      normalizeAndValidateLines([
        { accountId: A, debit: '-5' },
        { accountId: B, credit: '-5' },
      ]),
    ).toThrow(/negative/);
  });
});
