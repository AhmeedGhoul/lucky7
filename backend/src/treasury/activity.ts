import { MovementType as M } from '@prisma/client';
import type { TreasuryLocation } from './locations';

/**
 * What a treasury movement was, in the words of the Treasury tab (VP decision V14):
 * a transfer from Petty Cash to a bank is a cash deposit, from a bank to Petty Cash a cash
 * withdrawal, between the two banks a bank transfer. Other types keep their own name.
 */
export type MovementActivity =
  'BANK_TRANSFER' | 'CASH_DEPOSIT' | 'CASH_WITHDRAWAL' | Exclude<M, 'TRANSFER'>;

export function movementActivity(
  type: M,
  from: TreasuryLocation | null,
  to: TreasuryLocation | null,
): MovementActivity {
  if (type !== M.TRANSFER) return type;
  if (from === 'PETTY_CASH') return 'CASH_DEPOSIT';
  if (to === 'PETTY_CASH') return 'CASH_WITHDRAWAL';
  return 'BANK_TRANSFER';
}
