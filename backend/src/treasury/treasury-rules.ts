import { BadRequestException } from '@nestjs/common';
import type { TreasuryLocation } from './locations';

export const PETTY_CASH_DEPOSIT_MESSAGE =
  'Petty Cash cannot be the location of a deposit or withdrawal (VP decision V4); use a transfer';

/**
 * VP decision V4: deposits and withdrawals only touch Bank 1 / Bank 2.
 * Cash still moves to and from Petty Cash through transfers, including a deposit or withdrawal
 * of nature TRANSFER whose *counter* location is Petty Cash (it is posted as a plain transfer).
 * `pettyCashAllowed` comes from TREASURY_PETTY_CASH_DEPOSITS_ENABLED (default false).
 */
export function assertDepositLocation(
  location: TreasuryLocation,
  pettyCashAllowed: boolean,
): void {
  if (location === 'PETTY_CASH' && !pettyCashAllowed) {
    throw new BadRequestException(PETTY_CASH_DEPOSIT_MESSAGE);
  }
}
