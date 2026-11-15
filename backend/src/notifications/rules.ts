import { addDays } from '../common/dates';

/**
 * In-app notifications (spec §14.3). Pure rules over figures the services already compute:
 * nothing here reads or changes financial data, and nothing is stored. A notification disappears
 * by itself once the situation is fixed (the month paid, the To-Do done…).
 */
export type Severity = 'alert' | 'warning' | 'info';

/** Where tapping the notification goes in the app. */
export type Target =
  | { screen: 'approvals' }
  | { screen: 'nationalCommittee'; month: string }
  | { screen: 'todo'; id: string }
  | { screen: 'todos' }
  | { screen: 'operations'; filter?: 'unpaid' | 'partial' | 'contract' }
  | { screen: 'participant'; id: string }
  | { screen: 'budget' }
  | { screen: 'transactions'; filter: 'staleDrafts' | 'stalePending' }
  | { screen: 'people' }
  /** V31: offline edit conflicts. */
  | { screen: 'conflicts' };

export interface Notification {
  /** Stable while the situation lasts, e.g. "nc-overdue-2026-10". */
  id: string;
  kind: string;
  severity: Severity;
  title: string;
  body: string;
  target: Target;
}

export interface NcMonth {
  month: string; // YYYY-MM
  calculated: boolean;
  status: 'NOT_CALCULATED' | 'UNPAID' | 'PARTIAL' | 'PAID';
  outstanding: string;
  dueDate: string;
  overdue: boolean;
}

export interface OpenTodo {
  id: string;
  title: string;
  dueDate: string | null;
  overdue: boolean;
  dueToday: boolean;
}

export interface DecidedRequest {
  id: string;
  status: 'APPROVED' | 'REJECTED';
  summary: string;
  note: string | null;
}

export interface NotificationInput {
  today: string;
  isVp: boolean;
  approvalsWaiting: number;
  /** V31: open offline edit conflicts this user sees (VP Finance: everyone's). */
  openConflicts?: number;
  /** Finance Manager: their requests VP Finance decided in the last 7 days. */
  decided: DecidedRequest[];
  nc: NcMonth[];
  todos: OpenTodo[];
  exchange: {
    /** Unpaid or partly paid for more than [OVERDUE_DAYS] days after APD / realization. */
    overdueCount: number;
    overdueTotal: string;
    partialCount: number;
    contractMissingCount: number;
    /** V22: re-approved OGX participants the National Committee was not told about yet. */
    notReportedToNc: { id: string; fullName: string }[];
  };
  members: {
    heldCount: number;
    heldTotal: string;
    advancesCount: number;
    advancesTotal: string;
  };
  staleDrafts: number;
  stalePending: number;
  /** V25: the current semester budget's advice (alerts and warnings become notifications). */
  budget: {
    semester: string;
    advice: {
      id: string;
      kind: string;
      tone: 'alert' | 'warning' | 'good';
      title: string;
      body: string;
    }[];
  } | null;
}

/** An exchange amount is overdue this many days after the participant's APD / realization. */
export const EXCHANGE_OVERDUE_DAYS = 30;
/** "Pay by" reminders start this many days before the date. */
export const NC_REMIND_DAYS = 7;

const SEVERITY_RANK: Record<Severity, number> = {
  alert: 0,
  warning: 1,
  info: 2,
};
const plural = (n: number, one: string, many = `${one}s`) =>
  `${n} ${n === 1 ? one : many}`;

export function monthLabel(month: string): string {
  const [y, m] = month.split('-').map(Number);
  const name = new Date(Date.UTC(y, m - 1, 1)).toLocaleString('en-GB', {
    month: 'long',
    timeZone: 'UTC',
  });
  return `${name} ${y}`;
}

export function buildNotifications(input: NotificationInput): Notification[] {
  const out: Notification[] = [];
  const { today } = input;

  // ── Offline edit conflicts (V31) ──
  const conflicts = input.openConflicts ?? 0;
  if (conflicts > 0)
    out.push({
      id: 'sync-conflicts',
      kind: 'SYNC_CONFLICTS',
      severity: 'warning',
      title: input.isVp
        ? `${plural(conflicts, 'offline change')} ${conflicts === 1 ? 'clashes' : 'clash'} with newer versions: your decision`
        : `${plural(conflicts, 'change')} you made offline ${conflicts === 1 ? 'clashes' : 'clash'} with newer versions`,
      body: input.isVp
        ? 'Keep the current version, or apply the change made offline.'
        : 'Keep the current version; over someone else’s change, VP Finance decides.',
      target: { screen: 'conflicts' },
    });

  // ── Approvals (V17) ──
  if (input.isVp && input.approvalsWaiting > 0)
    out.push({
      id: 'approvals-waiting',
      kind: 'APPROVALS_WAITING',
      severity: 'warning',
      title: `${plural(input.approvalsWaiting, 'change')} wait for your approval`,
      body: 'Finance Manager actions that move money.',
      target: { screen: 'approvals' },
    });
  for (const d of input.decided)
    out.push({
      id: `approval-${d.id}`,
      kind: d.status === 'APPROVED' ? 'APPROVAL_APPROVED' : 'APPROVAL_REJECTED',
      severity: d.status === 'APPROVED' ? 'info' : 'warning',
      title:
        d.status === 'APPROVED'
          ? 'VP Finance approved your request'
          : 'VP Finance rejected your request',
      body: d.note ? `${d.summary} · ${d.note}` : d.summary,
      target: { screen: 'approvals' },
    });

  // ── National Committee (spec §8, §14.3 "payment due") ──
  for (const m of input.nc) {
    if (m.status === 'PAID') continue;
    const label = monthLabel(m.month);
    if (m.overdue)
      out.push({
        id: `nc-overdue-${m.month}`,
        kind: 'NC_OVERDUE',
        severity: 'alert',
        title: `DM: ${label} is late`,
        body: `${m.outstanding} TND still to pay. It was due by ${m.dueDate}.`,
        target: { screen: 'nationalCommittee', month: m.month },
      });
    else if (m.dueDate <= addDays(today, NC_REMIND_DAYS) && m.dueDate >= today)
      out.push({
        id: `nc-due-${m.month}`,
        kind: 'NC_DUE',
        severity: 'warning',
        title: `DM: pay ${label} by ${m.dueDate}`,
        body: m.calculated
          ? `${m.outstanding} TND still to pay.`
          : `About ${m.outstanding} TND. Check the counts and record the payment.`,
        target: { screen: 'nationalCommittee', month: m.month },
      });
  }

  // ── To-Do (spec §14.3 "overdue To-Do items") ──
  const tomorrow = addDays(today, 1);
  for (const t of input.todos) {
    if (t.overdue)
      out.push({
        id: `todo-overdue-${t.id}`,
        kind: 'TODO_OVERDUE',
        severity: 'alert',
        title: `To-Do late: ${t.title}`,
        body: `It was due on ${t.dueDate}.`,
        target: { screen: 'todo', id: t.id },
      });
    else if (t.dueToday)
      out.push({
        id: `todo-today-${t.id}`,
        kind: 'TODO_TODAY',
        severity: 'warning',
        title: `To-Do today: ${t.title}`,
        body: 'Due today.',
        target: { screen: 'todo', id: t.id },
      });
    else if (t.dueDate === tomorrow)
      out.push({
        id: `todo-tomorrow-${t.id}`,
        kind: 'TODO_TOMORROW',
        severity: 'info',
        title: `To-Do tomorrow: ${t.title}`,
        body: 'Due tomorrow.',
        target: { screen: 'todo', id: t.id },
      });
  }

  // ── Exchange collections (spec §14.3) ──
  const ex = input.exchange;
  if (ex.overdueCount > 0)
    out.push({
      id: 'exchange-overdue',
      kind: 'EXCHANGE_OVERDUE',
      severity: 'warning',
      title: `${plural(ex.overdueCount, 'participant')} still owe money`,
      body: `${ex.overdueTotal} TND, more than ${EXCHANGE_OVERDUE_DAYS} days after APD or realization.`,
      target: { screen: 'operations', filter: 'unpaid' },
    });
  if (ex.partialCount > 0)
    out.push({
      id: 'exchange-partial',
      kind: 'EXCHANGE_PARTIAL',
      severity: 'info',
      title: `${plural(ex.partialCount, 'participant')} paid only part`,
      body: 'Collect the rest and record it in Operations.',
      target: { screen: 'operations', filter: 'partial' },
    });
  if (ex.contractMissingCount > 0)
    out.push({
      id: 'exchange-contract',
      kind: 'CONTRACT_MISSING',
      severity: 'info',
      title: `${plural(ex.contractMissingCount, 'contract')} without an answer`,
      body: 'Say whether the contract is signed (Yes or No).',
      target: { screen: 'operations', filter: 'contract' },
    });

  for (const p of ex.notReportedToNc)
    out.push({
      id: `reapproval-not-reported-${p.id}`,
      kind: 'REAPPROVAL_NOT_REPORTED',
      severity: 'warning',
      title: `Tell the DM: ${p.fullName} was re-approved`,
      body: 'Mark it "Reported to the DM" once it is done.',
      target: { screen: 'participant', id: p.id },
    });

  // ── Semester budget (spec §14.3 "approaching or exceeding plan; revenue below plan") ──
  for (const a of input.budget?.advice ?? [])
    if (a.tone !== 'good')
      out.push({
        id: a.id,
        kind: a.kind,
        severity: a.tone,
        title: a.title,
        body: `${input.budget!.semester}: ${a.body}`,
        target: { screen: 'budget' },
      });

  // ── Member balances (spec §14.3 "unsettled member-held funds, overdue advances") ──
  const mb = input.members;
  if (mb.heldCount > 0)
    out.push({
      id: 'members-held',
      kind: 'MEMBER_HELD_FUNDS',
      severity: 'info',
      title: `${plural(mb.heldCount, 'member')} still hold LC money`,
      body: `${mb.heldTotal} TND to hand over to the treasury.`,
      target: { screen: 'people' },
    });
  if (mb.advancesCount > 0)
    out.push({
      id: 'members-advances',
      kind: 'MEMBER_ADVANCES',
      severity: 'info',
      title: `${plural(mb.advancesCount, 'open advance')}`,
      body: `${mb.advancesTotal} TND advanced and not settled yet.`,
      target: { screen: 'people' },
    });

  // ── Old drafts and reminders (A9) ──
  if (input.staleDrafts > 0)
    out.push({
      id: 'stale-drafts',
      kind: 'STALE_DRAFTS',
      severity: 'info',
      title: `${plural(input.staleDrafts, 'draft')} older than 7 days`,
      body: 'Finish them or mark them Done.',
      target: { screen: 'transactions', filter: 'staleDrafts' },
    });
  if (input.stalePending > 0)
    out.push({
      id: 'stale-pending',
      kind: 'STALE_PENDING',
      severity: 'info',
      title: `${plural(input.stalePending, 'pending reminder')} older than 7 days`,
      body: 'Has it happened? Mark it Done when it has.',
      target: { screen: 'transactions', filter: 'stalePending' },
    });

  // Most urgent first; the order inside a severity follows the sections above.
  return out
    .map((n, i) => ({ n, i }))
    .sort(
      (a, b) =>
        SEVERITY_RANK[a.n.severity] - SEVERITY_RANK[b.n.severity] || a.i - b.i,
    )
    .map(({ n }) => n);
}
