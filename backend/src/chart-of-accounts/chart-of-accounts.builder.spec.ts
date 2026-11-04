import { AccountClassification } from '@prisma/client';
import { buildChartOfAccounts, groupNameOf } from './chart-of-accounts.builder';

describe('buildChartOfAccounts', () => {
  const rows = buildChartOfAccounts();
  const postable = rows.filter((r) => r.isPostable);
  const byName = new Map(rows.map((r) => [r.name, r]));

  it('contains the 97 Appendix A accounts plus 8 internal control accounts', () => {
    const control = postable.filter(
      (r) => r.classification === AccountClassification.CONTROL,
    );
    expect(postable.length - control.length).toBe(97);
    expect(control.map((r) => r.systemKey).sort()).toEqual([
      'EXCHANGE_RECEIVABLES',
      'LOANS_PAYABLE',
      'MEMBER_ADVANCES',
      'MEMBER_HELD_FUNDS',
      'NC_PAYABLE',
      'OPENING_BALANCE_EQUITY',
      'OWED_TO_MEMBERS',
      'TREASURY_CORRECTIONS',
    ]);
  });

  it('has unique names and unique system keys', () => {
    expect(new Set(rows.map((r) => r.name)).size).toBe(rows.length);
    const keys = rows.map((r) => r.systemKey).filter((k) => k !== null);
    expect(new Set(keys).size).toBe(keys.length);
  });

  it('only P&L accounts are budgetable; cash and control accounts are not', () => {
    for (const r of postable) {
      const isCashOrControl =
        r.classification === AccountClassification.ASSET_CASH ||
        r.classification === AccountClassification.CONTROL;
      expect(r.isBudgetable).toBe(!isCashOrControl);
    }
  });

  it('marks the three treasury locations and Cash Shortage with system keys', () => {
    expect(byName.get('LC | Bank Account 1')?.systemKey).toBe('BANK_1');
    expect(byName.get('LC | Bank Account 2')?.systemKey).toBe('BANK_2');
    expect(byName.get('LC | Petty Cash')?.systemKey).toBe('PETTY_CASH');
    const shortage = byName.get('LC | Cash Shortage / Theft');
    expect(shortage?.systemKey).toBe('CASH_SHORTAGE');
    expect(shortage?.classification).toBe(AccountClassification.LOSS);
  });

  it('person-tracked control accounts require a person', () => {
    for (const key of [
      'MEMBER_HELD_FUNDS',
      'OWED_TO_MEMBERS',
      'MEMBER_ADVANCES',
    ]) {
      expect(rows.find((r) => r.systemKey === key)?.requiresPerson).toBe(true);
    }
  });

  it('every parent exists, is a non-postable group, and comes before its children', () => {
    rows.forEach((r, i) => {
      if (r.parentName === null) return;
      const parentIndex = rows.findIndex((p) => p.name === r.parentName);
      expect(parentIndex).toBeGreaterThanOrEqual(0);
      expect(parentIndex).toBeLessThan(i);
      expect(rows[parentIndex].isPostable).toBe(false);
    });
  });

  it('normalizes inconsistent group spellings from the spec', () => {
    expect(groupNameOf('LC | EwA Revenues: Local Volunteer')).toBe(
      'LC | EwA Revenue',
    );
    expect(groupNameOf('LC | EwA Cost: Entity EwA Inititives')).toBe(
      'LC | EwA Costs',
    );
    expect(groupNameOf('LC | Bank Fees')).toBeNull();
  });

  it('revenue is credit-normal; costs and cash are debit-normal', () => {
    expect(
      byName.get('LC | Direct Revenue: iGV Partner Fee')?.normalBalance,
    ).toBe('CREDIT');
    expect(
      byName.get('LC | Direct Revenue: iGV Discounts (contra account)')
        ?.normalBalance,
    ).toBe('DEBIT');
    expect(byName.get('LC | Overhead Costs: (Office)')?.normalBalance).toBe(
      'DEBIT',
    );
    expect(byName.get('LC | Petty Cash')?.normalBalance).toBe('DEBIT');
  });
});
