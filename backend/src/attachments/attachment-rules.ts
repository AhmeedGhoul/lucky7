import { TransactionStatus } from '@prisma/client';

/** What a receipt is attached to. Treasury movements can be added later as another kind. */
export type AttachmentParent =
  | { kind: 'TRANSACTION'; status: TransactionStatus }
  | { kind: 'EXCHANGE_PAYMENT' };

/**
 * Proof never blocks saving or marking Done (spec §7.3), so adding is always allowed.
 * Removing is allowed only while nothing has posted: on Draft / Pending transactions.
 * Done (and reversed) transactions and exchange payments are posted, hence immutable:
 * their proof can only be ADDED, never replaced or deleted.
 */
export function canDeleteAttachment(parent: AttachmentParent): boolean {
  return (
    parent.kind === 'TRANSACTION' &&
    (parent.status === TransactionStatus.DRAFT ||
      parent.status === TransactionStatus.PENDING)
  );
}
