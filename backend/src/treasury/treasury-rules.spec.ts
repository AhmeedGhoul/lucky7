import { BadRequestException } from '@nestjs/common';
import {
  assertDepositLocation,
  PETTY_CASH_DEPOSIT_MESSAGE,
} from './treasury-rules';

describe('assertDepositLocation (VP decision V4)', () => {
  it.each(['BANK_1', 'BANK_2'] as const)('accepts %s', (location) => {
    expect(() => assertDepositLocation(location, false)).not.toThrow();
  });

  it('refuses Petty Cash while the flag is off', () => {
    expect(() => assertDepositLocation('PETTY_CASH', false)).toThrow(
      new BadRequestException(PETTY_CASH_DEPOSIT_MESSAGE),
    );
  });

  it('accepts Petty Cash when TREASURY_PETTY_CASH_DEPOSITS_ENABLED=true', () => {
    expect(() => assertDepositLocation('PETTY_CASH', true)).not.toThrow();
  });
});
