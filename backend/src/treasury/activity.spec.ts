import { movementActivity } from './activity';

describe('movementActivity (V14)', () => {
  it('names transfers by where the cash goes', () => {
    expect(movementActivity('TRANSFER', 'PETTY_CASH', 'BANK_1')).toBe(
      'CASH_DEPOSIT',
    );
    expect(movementActivity('TRANSFER', 'BANK_2', 'PETTY_CASH')).toBe(
      'CASH_WITHDRAWAL',
    );
    expect(movementActivity('TRANSFER', 'BANK_1', 'BANK_2')).toBe(
      'BANK_TRANSFER',
    );
  });

  it('keeps the other movement types', () => {
    expect(movementActivity('MEMBER_HANDOVER', null, 'BANK_1')).toBe(
      'MEMBER_HANDOVER',
    );
    expect(movementActivity('MEMBER_REIMBURSEMENT', 'BANK_1', null)).toBe(
      'MEMBER_REIMBURSEMENT',
    );
  });
});
