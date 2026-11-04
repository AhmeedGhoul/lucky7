import { AccountClassification, NormalBalance } from '@prisma/client';
import {
  APPENDIX_A_ACCOUNTS,
  CONTROL_ACCOUNTS,
  GROUP_ALIASES,
  SYSTEM_KEYS_BY_NAME,
} from './chart-of-accounts.data';

/** Classifications that appear in the P&L (and therefore in the semester budget). */
export const PNL_CLASSIFICATIONS: ReadonlySet<AccountClassification> = new Set([
  AccountClassification.REVENUE,
  AccountClassification.CONTRA_REVENUE,
  AccountClassification.DIRECT_COST,
  AccountClassification.EXPENSE,
  AccountClassification.OVERHEAD,
  AccountClassification.AFFILIATION_FEE,
  AccountClassification.LOSS,
]);

export interface AccountSeedRow {
  name: string;
  systemKey: string | null;
  classification: AccountClassification;
  normalBalance: NormalBalance;
  /** Name of the parent group node, or null for top-level accounts. */
  parentName: string | null;
  isPostable: boolean;
  isBudgetable: boolean;
  requiresPerson: boolean;
  isSystem: boolean;
  sortOrder: number;
}

/** Revenue increases with credits; everything else we hold (costs, cash) increases with debits. */
export function normalBalanceFor(c: AccountClassification): NormalBalance {
  return c === AccountClassification.REVENUE
    ? NormalBalance.CREDIT
    : NormalBalance.DEBIT;
}

/** "LC | Direct Revenue: iGV Partner Fee" -> "LC | Direct Revenue"; no colon -> null. */
export function groupNameOf(accountName: string): string | null {
  const idx = accountName.indexOf(':');
  if (idx === -1) return null;
  const raw = accountName.slice(0, idx).trim();
  return GROUP_ALIASES[raw] ?? raw;
}

/**
 * Builds every Chart of Accounts row in a deterministic order:
 * group nodes first (so parents exist before children), then Appendix A, then control accounts.
 */
export function buildChartOfAccounts(): AccountSeedRow[] {
  const groups = new Map<string, AccountClassification>();
  for (const [name, classification] of APPENDIX_A_ACCOUNTS) {
    const group = groupNameOf(name);
    if (group === null) continue;
    // A group is a revenue group if it holds any revenue; otherwise it takes its first child's class.
    const current = groups.get(group);
    if (
      current === undefined ||
      classification === AccountClassification.REVENUE
    ) {
      groups.set(group, classification);
    }
  }

  const rows: AccountSeedRow[] = [];
  let sortOrder = 0;

  for (const [name, classification] of groups) {
    rows.push({
      name,
      systemKey: null,
      classification,
      normalBalance: normalBalanceFor(classification),
      parentName: null,
      isPostable: false, // header nodes only group accounts
      isBudgetable: false,
      requiresPerson: false,
      isSystem: true,
      sortOrder: sortOrder++,
    });
  }

  for (const [name, classification] of APPENDIX_A_ACCOUNTS) {
    const systemKey = SYSTEM_KEYS_BY_NAME[name] ?? null;
    rows.push({
      name,
      systemKey,
      classification,
      normalBalance: normalBalanceFor(classification),
      parentName: groupNameOf(name),
      isPostable: true,
      isBudgetable: PNL_CLASSIFICATIONS.has(classification),
      requiresPerson: false,
      isSystem: systemKey !== null,
      sortOrder: sortOrder++,
    });
  }

  for (const acc of CONTROL_ACCOUNTS) {
    rows.push({
      name: acc.name,
      systemKey: acc.systemKey,
      classification: AccountClassification.CONTROL,
      normalBalance: acc.normalBalance,
      parentName: null,
      isPostable: true,
      isBudgetable: false,
      requiresPerson: acc.requiresPerson,
      isSystem: true,
      sortOrder: sortOrder++,
    });
  }

  return rows;
}
