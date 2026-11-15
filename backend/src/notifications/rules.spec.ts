import { buildNotifications, monthLabel, NotificationInput } from './rules';

const base: NotificationInput = {
  today: '2026-11-13',
  isVp: true,
  approvalsWaiting: 0,
  decided: [],
  nc: [],
  todos: [],
  exchange: {
    overdueCount: 0,
    overdueTotal: '0.000',
    partialCount: 0,
    notReportedToNc: [],
    contractMissingCount: 0,
  },
  members: {
    heldCount: 0,
    heldTotal: '0.000',
    advancesCount: 0,
    advancesTotal: '0.000',
  },
  staleDrafts: 0,
  stalePending: 0,
  budget: null,
};
const kinds = (input: Partial<NotificationInput>) =>
  buildNotifications({ ...base, ...input }).map((n) => n.kind);

describe('notification rules (spec §14.3)', () => {
  it('nothing to say: no notification', () => {
    expect(buildNotifications(base)).toEqual([]);
  });

  it('National Committee: late month = alert; due within 7 days = warning; later = nothing', () => {
    const month = (m: string, dueDate: string, overdue = false) => ({
      month: m,
      calculated: true,
      status: 'UNPAID' as const,
      outstanding: '798.180',
      dueDate,
      overdue,
    });
    const out = buildNotifications({
      ...base,
      nc: [
        month('2026-09', '2026-10-31', true),
        month('2026-10', '2026-11-18'),
        month('2026-11', '2026-12-31'),
      ],
    });
    expect(out.map((n) => n.id)).toEqual([
      'nc-overdue-2026-09',
      'nc-due-2026-10',
    ]);
    expect(out[0].severity).toBe('alert');
    expect(out[0].title).toBe('DM: September 2026 is late');
    expect(out[1].target).toEqual({
      screen: 'nationalCommittee',
      month: '2026-10',
    });
  });

  it('To-Do: late, today, tomorrow; later items say nothing', () => {
    const t = (
      id: string,
      dueDate: string,
      overdue = false,
      dueToday = false,
    ) => ({
      id,
      title: `Task ${id}`,
      dueDate,
      overdue,
      dueToday,
    });
    expect(
      kinds({
        todos: [
          t('a', '2026-11-10', true),
          t('b', '2026-11-13', false, true),
          t('c', '2026-11-14'),
          t('d', '2026-11-30'),
        ],
      }),
    ).toEqual(['TODO_OVERDUE', 'TODO_TODAY', 'TODO_TOMORROW']);
  });

  it('approvals: VP Finance sees what waits; a Finance Manager sees decisions', () => {
    expect(kinds({ approvalsWaiting: 2 })).toEqual(['APPROVALS_WAITING']);
    // V31: open offline conflicts, for VP Finance (everyone's) and for the owner.
    expect(kinds({ openConflicts: 1 })).toEqual(['SYNC_CONFLICTS']);
    expect(kinds({ isVp: false, openConflicts: 2 })).toEqual([
      'SYNC_CONFLICTS',
    ]);
    expect(kinds({ isVp: false, approvalsWaiting: 2 })).toEqual([]);
    const out = buildNotifications({
      ...base,
      isVp: false,
      decided: [
        {
          id: 'r1',
          status: 'REJECTED',
          summary: 'Transfer 25.000 TND',
          note: 'No receipt',
        },
      ],
    });
    expect(out[0].kind).toBe('APPROVAL_REJECTED');
    expect(out[0].body).toBe('Transfer 25.000 TND · No receipt');
  });

  it('exchange, members and old drafts; most urgent first', () => {
    expect(
      kinds({
        exchange: {
          overdueCount: 3,
          overdueTotal: '750.000',
          partialCount: 1,
          contractMissingCount: 4,
          notReportedToNc: [],
        },
        members: {
          heldCount: 1,
          heldTotal: '50.000',
          advancesCount: 0,
          advancesTotal: '0.000',
        },
        staleDrafts: 2,
        todos: [
          {
            id: 'x',
            title: 'Pay rent',
            dueDate: '2026-11-01',
            overdue: true,
            dueToday: false,
          },
        ],
      }),
    ).toEqual([
      'TODO_OVERDUE',
      'EXCHANGE_OVERDUE',
      'EXCHANGE_PARTIAL',
      'CONTRACT_MISSING',
      'MEMBER_HELD_FUNDS',
      'STALE_DRAFTS',
    ]);
  });

  it('V22: a re-approved participant not reported to the NC = warning, one per participant, until reported', () => {
    const out = buildNotifications({
      ...base,
      exchange: {
        ...base.exchange,
        notReportedToNc: [
          { id: 'p1', fullName: 'Demo One' },
          { id: 'p2', fullName: 'Demo Two' },
        ],
      },
    });
    expect(out.map((n) => n.kind)).toEqual([
      'REAPPROVAL_NOT_REPORTED',
      'REAPPROVAL_NOT_REPORTED',
    ]);
    expect(out[0]).toMatchObject({
      id: 'reapproval-not-reported-p1',
      severity: 'warning',
      target: { screen: 'participant', id: 'p1' },
    });
    expect(out[0].title).toContain('Demo One');
    expect(kinds({})).not.toContain('REAPPROVAL_NOT_REPORTED');
  });

  it('month labels', () => {
    expect(monthLabel('2026-01')).toBe('January 2026');
  });

  it('V25: budget alerts and warnings become notifications; good news stays on the budget screen', () => {
    const out = buildNotifications({
      ...base,
      budget: {
        semester: 'Semester 1 2026.27',
        advice: [
          {
            id: 'budget-over-a',
            kind: 'BUDGET_OVER',
            tone: 'alert',
            title: 'Over budget: Office',
            body: 'Too much.',
          },
          {
            id: 'budget-behind-b',
            kind: 'BUDGET_REVENUE_BEHIND',
            tone: 'warning',
            title: 'Revenue behind plan: iGV',
            body: 'Catch up.',
          },
          {
            id: 'budget-costs-good',
            kind: 'BUDGET_COSTS_GOOD',
            tone: 'good',
            title: 'Good job',
            body: 'Well done.',
          },
        ],
      },
    });
    expect(out.map((n) => n.id)).toEqual(['budget-over-a', 'budget-behind-b']);
    expect(out[0]).toMatchObject({
      severity: 'alert',
      body: 'Semester 1 2026.27: Too much.',
      target: { screen: 'budget' },
    });
  });
  it.todo('Event scenario projected deficit  [dropped by VP decision V16]');
  it.todo('Projected cash shortfall  [dropped by VP decision V16]');
  it.todo(
    'Unresolved reconciliation differences  [Reconcile hidden by VP decision V2]',
  );
});
