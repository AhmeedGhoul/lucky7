import { describe, expect, it } from 'vitest';
import { LOCATION_LABEL, METHOD_LABEL, methodText, postable, shortAccount } from '../domain';

describe('labels and accounts', () => {
  it('names the banks UIB and Attijari (V38)', () => {
    expect(LOCATION_LABEL.BANK_1).toBe('UIB');
    expect(LOCATION_LABEL.BANK_2).toBe('Attijari');
    expect(METHOD_LABEL.CASH).toBe('Cash');
  });

  it('shortens chart account names', () => {
    expect(shortAccount('LC | Overhead Costs: (Office)')).toBe('Office');
    expect(shortAccount('LC | Direct Revenue: iGV Refunds & Returns (contra account)')).toBe('iGV Refunds & Returns');
    expect(shortAccount('LC | UIB')).toBe('UIB');
  });

  it('says whose money paid, including LC money given to a member (V39)', () => {
    const ali = { id: 'm1', fullName: 'Ali' };
    expect(methodText({ paymentSource: 'MEMBER_ADVANCE', paymentMethod: 'CASH' }, ali)).toBe('LC money given to Ali');
    expect(methodText({ paymentSource: 'PERSONAL_FUNDS', paymentMethod: 'CASH' }, ali)).toBe("Ali's own money");
    expect(methodText({ paymentSource: 'PETTY_CASH', paymentMethod: 'CASH' })).toBe('Petty Cash');
    expect(methodText({ paymentSource: 'BANK_2', paymentMethod: 'BANK_2' })).toBe('Attijari');
  });

  it('keeps only postable accounts, with their group', () => {
    const tree = [
      {
        id: 'g',
        name: 'LC | Overhead Costs',
        classification: 'OVERHEAD',
        isPostable: false,
        isRefund: false,
        children: [{ id: 'a', name: 'LC | Overhead Costs: (Office)', classification: 'OVERHEAD', isPostable: true, isRefund: false, children: [] }],
      },
    ];
    expect(postable(tree).map((a) => [a.id, a.group])).toEqual([['a', 'Overhead Costs']]);
  });
});
