import { TransactionStatus } from '@prisma/client';
import { canDeleteAttachment } from './attachment-rules';

describe('canDeleteAttachment (add-only once posted)', () => {
  it.each([
    [TransactionStatus.DRAFT, true],
    [TransactionStatus.PENDING, true],
    [TransactionStatus.DONE, false],
    [TransactionStatus.VOIDED, false],
  ])('transaction %s → %s', (status, expected) => {
    expect(canDeleteAttachment({ kind: 'TRANSACTION', status })).toBe(expected);
  });

  it('never on exchange payments (always posted)', () => {
    expect(canDeleteAttachment({ kind: 'EXCHANGE_PAYMENT' })).toBe(false);
  });
});
