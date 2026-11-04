import { Prisma } from '@prisma/client';

/** Money as accepted by the ledger: a decimal string ("100.000") or a Prisma Decimal. Never a JS number. */
export type MoneyInput = string | Prisma.Decimal;

export interface LineInput {
  accountId: string;
  debit?: MoneyInput;
  credit?: MoneyInput;
  personId?: string | null;
}

export interface NormalizedLine {
  accountId: string;
  debit: Prisma.Decimal;
  credit: Prisma.Decimal;
  personId: string | null;
}

export class LedgerValidationError extends Error {}

const ZERO = new Prisma.Decimal(0);
const MAX_DECIMALS = 3;

export function toMoney(value: MoneyInput | undefined): Prisma.Decimal {
  if (value === undefined) return ZERO;
  if (typeof value !== 'string' && !Prisma.Decimal.isDecimal(value)) {
    throw new LedgerValidationError(
      'Money must be a decimal string or Decimal, never a number',
    );
  }
  let d: Prisma.Decimal;
  try {
    d = new Prisma.Decimal(value);
  } catch {
    throw new LedgerValidationError(`Invalid money value: "${String(value)}"`);
  }
  if (!d.isFinite()) throw new LedgerValidationError('Money must be finite');
  if (d.decimalPlaces() > MAX_DECIMALS) {
    throw new LedgerValidationError(
      `Money has more than ${MAX_DECIMALS} decimals: ${d.toString()}`,
    );
  }
  return d;
}

/**
 * Pure checks run before anything touches the database:
 * at least 2 lines, each line is exactly one positive side, and debits = credits.
 */
export function normalizeAndValidateLines(
  lines: LineInput[],
): NormalizedLine[] {
  if (lines.length < 2) {
    throw new LedgerValidationError('A journal entry needs at least 2 lines');
  }
  const normalized = lines.map((line, i) => {
    const debit = toMoney(line.debit);
    const credit = toMoney(line.credit);
    if (debit.isNegative() || credit.isNegative()) {
      throw new LedgerValidationError(
        `Line ${i + 1}: amounts cannot be negative`,
      );
    }
    if (debit.isZero() === credit.isZero()) {
      throw new LedgerValidationError(
        `Line ${i + 1}: set exactly one of debit or credit`,
      );
    }
    return {
      accountId: line.accountId,
      debit,
      credit,
      personId: line.personId ?? null,
    };
  });

  const totalDebit = normalized.reduce((sum, l) => sum.plus(l.debit), ZERO);
  const totalCredit = normalized.reduce((sum, l) => sum.plus(l.credit), ZERO);
  if (!totalDebit.equals(totalCredit)) {
    throw new LedgerValidationError(
      `Entry is unbalanced: debits ${totalDebit.toFixed(3)} ≠ credits ${totalCredit.toFixed(3)}`,
    );
  }
  return normalized;
}
