import { AccountClassification as C } from '@prisma/client';
import { buildChartOfAccounts } from './chart-of-accounts.builder';
import {
  AccountNode,
  AccountRow,
  buildAccountTree,
} from './chart-of-accounts.tree';

/** The real seeded chart, turned into DB-like rows with ids = names. */
function seedRows(): AccountRow[] {
  return buildChartOfAccounts().map((r) => ({
    id: r.name,
    name: r.name,
    classification: r.classification,
    parentId: r.parentName,
    isPostable: r.isPostable,
    isActive: true,
    sortOrder: r.sortOrder,
  }));
}

const leaves = (nodes: AccountNode[]): AccountNode[] =>
  nodes.flatMap((n) => (n.isPostable ? [n] : n.children));

describe('buildAccountTree', () => {
  it('income returns only revenue and contra-revenue accounts', () => {
    const all = leaves(buildAccountTree(seedRows(), 'income'));
    expect(all.length).toBeGreaterThan(0);
    expect(new Set(all.map((a) => a.classification))).toEqual(
      new Set([C.REVENUE, C.CONTRA_REVENUE]),
    );
    expect(
      all
        .filter((a) => a.isRefund)
        .every((a) => a.classification === C.CONTRA_REVENUE),
    ).toBe(true);
  });

  it('expense returns only cost/expense/overhead/affiliation/loss accounts', () => {
    const all = leaves(buildAccountTree(seedRows(), 'expense'));
    const allowed: C[] = [
      C.DIRECT_COST,
      C.EXPENSE,
      C.OVERHEAD,
      C.AFFILIATION_FEE,
      C.LOSS,
    ];
    expect(all.length).toBeGreaterThan(0);
    expect(all.every((a) => allowed.includes(a.classification))).toBe(true);
  });

  it('never returns internal control or cash accounts', () => {
    for (const dir of ['income', 'expense', undefined] as const) {
      const all = leaves(buildAccountTree(seedRows(), dir));
      expect(
        all.some(
          (a) =>
            a.classification === C.CONTROL || a.classification === C.ASSET_CASH,
        ),
      ).toBe(false);
    }
  });

  it('groups hold only postable children and empty groups are dropped', () => {
    const tree = buildAccountTree(seedRows(), 'income');
    for (const g of tree.filter((n) => !n.isPostable)) {
      expect(g.children.length).toBeGreaterThan(0);
      expect(g.children.every((c) => c.isPostable)).toBe(true);
    }
  });

  it('skips inactive accounts and keeps chart order', () => {
    const rows: AccountRow[] = [
      {
        id: 'g',
        name: 'G',
        classification: C.EXPENSE,
        parentId: null,
        isPostable: false,
        isActive: true,
        sortOrder: 0,
      },
      {
        id: 'b',
        name: 'G: B',
        classification: C.EXPENSE,
        parentId: 'g',
        isPostable: true,
        isActive: true,
        sortOrder: 2,
      },
      {
        id: 'a',
        name: 'G: A',
        classification: C.EXPENSE,
        parentId: 'g',
        isPostable: true,
        isActive: true,
        sortOrder: 1,
      },
      {
        id: 'x',
        name: 'G: X',
        classification: C.EXPENSE,
        parentId: 'g',
        isPostable: true,
        isActive: false,
        sortOrder: 3,
      },
    ];
    const [g] = buildAccountTree(rows, 'expense');
    expect(g.children.map((c) => c.id)).toEqual(['a', 'b']);
  });
});
