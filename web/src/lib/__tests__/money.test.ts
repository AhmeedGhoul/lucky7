import { describe, expect, it } from 'vitest';
import { D, fmt, parseAmount, sum } from '../money';

describe('money (exact decimals, TND, 3 places)', () => {
  it('formats with thousands and 3 decimals, minus sign for negatives', () => {
    expect(fmt('1234.5')).toBe('1 234.500');
    expect(fmt('-150')).toBe('−150.000');
    expect(fmt('0')).toBe('0.000');
    expect(fmt('12.3', { sign: true })).toBe('+12.300');
  });

  it('parses what people type into an API string, refusing zero and bad input', () => {
    expect(parseAmount('1 200,5')).toBe('1200.500');
    expect(parseAmount('0.125')).toBe('0.125');
    expect(parseAmount('0')).toBeNull();
    expect(parseAmount('1.2345')).toBeNull();
    expect(parseAmount('abc')).toBeNull();
  });

  it('adds exactly (no float drift)', () => {
    expect(sum([{ a: '0.1' }, { a: '0.2' }], (r) => r.a).toFixed(3)).toBe('0.300');
    expect(D('798.180').times(11).toFixed(3)).toBe('8779.980');
  });
});

describe('parseAmountOrZero (V41)', () => {
  it('accepts 0 for an exchange payment, still refuses bad input', async () => {
    const { parseAmountOrZero } = await import('../money');
    expect(parseAmountOrZero('0')).toBe('0.000');
    expect(parseAmountOrZero('12,5')).toBe('12.500');
    expect(parseAmountOrZero('-1')).toBeNull();
    expect(parseAmountOrZero('')).toBeNull();
  });
});
