import { ValidateBy, ValidationOptions } from 'class-validator';
import { isValidDateOnly } from './dates';

/** Up to 11 integer digits and 3 decimals: fits NUMERIC(14,3). */
const MONEY_RE = /^\d{1,11}(\.\d{1,3})?$/;

/**
 * Money must arrive as a decimal STRING ("100.500"), never as a JSON number:
 * JSON numbers are binary floats in most clients and can silently lose precision.
 * Rejects negative numbers, zero and more than 3 decimals.
 */
export function IsMoney(options?: ValidationOptions): PropertyDecorator {
  return ValidateBy(
    {
      name: 'isMoney',
      validator: {
        validate: (value: unknown) =>
          typeof value === 'string' &&
          MONEY_RE.test(value) &&
          /[1-9]/.test(value),
        defaultMessage: () =>
          '$property must be a positive decimal string with at most 3 decimals, e.g. "100.500"',
      },
    },
    options,
  );
}

/** A real calendar date as "YYYY-MM-DD". */
export function IsDateOnly(options?: ValidationOptions): PropertyDecorator {
  return ValidateBy(
    {
      name: 'isDateOnly',
      validator: {
        validate: (value: unknown) =>
          typeof value === 'string' && isValidDateOnly(value),
        defaultMessage: () =>
          '$property must be a valid date in YYYY-MM-DD format',
      },
    },
    options,
  );
}

/** Like IsMoney, but zero is allowed (e.g. a counted cash balance of 0.000). */
export function IsNonNegativeMoney(
  options?: ValidationOptions,
): PropertyDecorator {
  return ValidateBy(
    {
      name: 'isNonNegativeMoney',
      validator: {
        validate: (value: unknown) =>
          typeof value === 'string' && MONEY_RE.test(value),
        defaultMessage: () =>
          '$property must be a decimal string ≥ 0 with at most 3 decimals, e.g. "450.000"',
      },
    },
    options,
  );
}
