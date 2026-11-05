import { AccountClassification, TransactionType } from '@prisma/client';
import { ACCOUNT_CLASSES_BY_TYPE } from '../transactions/transaction-rules';

export type AccountDirection = 'income' | 'expense';

/** The DB fields the picker tree needs. */
export interface AccountRow {
  id: string;
  name: string;
  classification: AccountClassification;
  parentId: string | null;
  isPostable: boolean;
  isActive: boolean;
  sortOrder: number;
}

export interface AccountNode {
  id: string;
  name: string;
  classification: AccountClassification;
  isPostable: boolean;
  /** Contra-revenue: shown as "Refund / Discount" (decision D1). */
  isRefund: boolean;
  children: AccountNode[];
}

const DIRECTION_TYPE: Record<AccountDirection, TransactionType> = {
  income: TransactionType.INCOME,
  expense: TransactionType.EXPENSE,
};

/** Only P&L classes a transaction may use; internal (CONTROL) and cash accounts never appear. */
function allowedClasses(
  direction?: AccountDirection,
): ReadonlySet<AccountClassification> {
  if (direction)
    return new Set(ACCOUNT_CLASSES_BY_TYPE[DIRECTION_TYPE[direction]]);
  return new Set([
    ...ACCOUNT_CLASSES_BY_TYPE[TransactionType.INCOME],
    ...ACCOUNT_CLASSES_BY_TYPE[TransactionType.EXPENSE],
  ]);
}

/**
 * Builds the account picker hierarchy (groups → accounts), sorted by sortOrder.
 * Accounts outside the direction, inactive ones, and groups left without postable children are dropped.
 */
export function buildAccountTree(
  rows: readonly AccountRow[],
  direction?: AccountDirection,
): AccountNode[] {
  const allowed = allowedClasses(direction);
  const sorted = [...rows]
    .filter((r) => r.isActive)
    .sort((a, b) => a.sortOrder - b.sortOrder);
  const node = (r: AccountRow): AccountNode => ({
    id: r.id,
    name: r.name,
    classification: r.classification,
    isPostable: r.isPostable,
    isRefund: r.classification === AccountClassification.CONTRA_REVENUE,
    children: [],
  });

  const groups = new Map<string, AccountNode>();
  for (const r of sorted) if (!r.isPostable) groups.set(r.id, node(r));

  const roots: AccountNode[] = [];
  const rootIds = new Set<string>();
  for (const r of sorted) {
    if (!r.isPostable || !allowed.has(r.classification)) continue;
    const parent = r.parentId ? groups.get(r.parentId) : undefined;
    if (parent) {
      parent.children.push(node(r));
      if (!rootIds.has(parent.id)) {
        rootIds.add(parent.id);
        roots.push(parent);
      }
    } else {
      roots.push(node(r));
    }
  }
  // Keep the chart's order for roots too.
  const order = new Map(sorted.map((r, i) => [r.id, i]));
  return roots.sort((a, b) => order.get(a.id)! - order.get(b.id)!);
}
