import { COUNTED_PARTICIPANTS } from '../exchange/exchange.service';
import { Injectable } from '@nestjs/common';
import {
  Prisma,
  ReconciliationStatus,
  TransactionStatus,
} from '@prisma/client';
import { Clock } from '../common/clock';
import { parseDateOnly, todayIn } from '../common/dates';
import { collectionAmounts } from '../exchange/payment-status';
import { ApprovalsService } from '../approvals/approvals.service';
import { BudgetService } from '../budget/budget.service';
import type { AuthUser } from '../auth/auth.types';
import { NationalCommitteeService } from '../national-committee/national-committee.service';
import { TodosService } from '../todos/todos.service';
import { PrismaService } from '../prisma/prisma.service';
import { PnlService } from '../reports/pnl.service';
import { TreasuryService } from '../treasury/treasury.service';
import { lastMonths, STALE_DAYS, staleUntil } from './dashboard-summary';

const TREND_MONTHS = 6;

interface Position {
  amount: string;
}
const summarize = (rows: Position[]) => ({
  count: rows.length,
  total: rows
    .reduce((s, r) => s.plus(r.amount), new Prisma.Decimal(0))
    .toFixed(3),
});

/**
 * Spec §14.1 dashboard, actuals only. Read-only aggregation of existing services:
 * every P&L figure comes from PnlService (never recalculated here), every balance from TreasuryService.
 */
@Injectable()
export class DashboardService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly pnl: PnlService,
    private readonly treasury: TreasuryService,
    private readonly clock: Clock,
    private readonly approvals: ApprovalsService,
    private readonly nc: NationalCommitteeService,
    private readonly todos: TodosService,
    private readonly budgets: BudgetService,
  ) {}

  async summary(user?: AuthUser) {
    const now = this.clock.now();
    const today = todayIn(now);
    const months = lastMonths(today, TREND_MONTHS);
    const until = staleUntil(today);

    const [balances, positions, reports, investigating, stale, exchange] =
      await Promise.all([
        this.treasury.balances(),
        this.treasury.memberPositions(),
        Promise.all(
          months.map((month) => this.pnl.report({ period: 'month', month })),
        ),
        this.prisma.reconciliation.count({
          where: { status: ReconciliationStatus.UNDER_INVESTIGATION },
        }),
        this.prisma.financialEvent.groupBy({
          by: ['status'],
          where: {
            status: {
              in: [TransactionStatus.DRAFT, TransactionStatus.PENDING],
            },
            date: { lte: parseDateOnly(until) },
          },
          _count: { _all: true },
        }),
        this.exchangeSummary(),
      ]);

    const current = reports[reports.length - 1];
    const staleCount = (s: TransactionStatus) =>
      stale.find((g) => g.status === s)?._count._all ?? 0;

    // V25: the current semester's budget at a glance (null when it has none).
    const budget = await this.budgets.current();
    return {
      budget: budget && {
        semesterId: budget.semester.id,
        semester: budget.semester.label,
        elapsedPercent: budget.elapsedPercent,
        revenue: budget.totals.revenue,
        costs: budget.totals.costs,
        net: budget.totals.net,
        alerts: budget.advice.filter((a) => a.tone === 'alert').length,
        warnings: budget.advice.filter((a) => a.tone === 'warning').length,
        topAdvice: budget.advice[0] ?? null,
      },
      // V17: Finance Manager changes waiting for VP Finance.
      approvalsPending: await this.approvals.countPending(),
      treasury: {
        locations: balances.locations,
        total: balances.treasuryTotal,
      },
      // Spec §3.2/§14.1: member balances are control accounts, never part of the treasury total.
      members: {
        memberHeldFunds: balances.memberHeldFunds,
        owedToMembers: balances.owedToMembers,
        memberAdvances: balances.memberAdvances,
      },
      thisMonth: {
        month: months[months.length - 1],
        range: current.range,
        income: current.netRevenue,
        expenses: current.totalExpenses,
        net: current.net,
        result: current.result,
      },
      trend: reports.map((r, i) => ({
        month: months[i],
        label: r.range.label,
        net: r.net,
        result: r.result,
      })),
      attention: {
        memberHeldFunds: summarize(positions.memberHeldFunds),
        owedToMembers: summarize(positions.owedToMembers),
        memberAdvances: summarize(positions.memberAdvances),
        reconciliationsUnderInvestigation: investigating,
        staleDrafts: staleCount(TransactionStatus.DRAFT),
        stalePending: staleCount(TransactionStatus.PENDING),
        staleDays: STALE_DAYS,
        staleUntil: until,
      },
      exchange,
      // Spec §14.1: what is still owed to the National Committee (oldest first).
      nationalCommittee: (await this.nc.openMonths()).map((m) => ({
        month: m.month,
        calculated: m.calculated,
        total: m.total,
        paid: m.paid,
        outstanding: m.outstanding,
        status: m.status,
        dueDate: m.dueDate,
        overdue: m.overdue,
      })),
      todos: await this.todoSummary(user),
    };
  }

  /** The logged-in user's open To-Do items (spec §12). */
  private async todoSummary(user?: AuthUser) {
    if (!user) return { open: 0, overdue: 0, dueToday: 0, next: [] };
    const open = await this.todos.open(user.id);
    return {
      open: open.length,
      overdue: open.filter((t) => t.overdue).length,
      dueToday: open.filter((t) => t.dueToday).length,
      next: open.slice(0, 3).map((t) => ({
        id: t.id,
        title: t.title,
        dueDate: t.dueDate,
        priority: t.priority,
        overdue: t.overdue,
        dueToday: t.dueToday,
      })),
    };
  }

  /** Exchange amounts due (R11). Never posted: payments reach the P&L only through their journal entries. */
  private async exchangeSummary() {
    const rows = await this.prisma.exchangeParticipant.findMany({
      // V35: the OGX forecast (accepted, not approved) is not owed yet.
      where: COUNTED_PARTICIPANTS,
      select: {
        needsReview: true,
        collection: {
          select: {
            expectedAmount: true,
            reapprovedAt: true,
            payments: { select: { amount: true, reversedAt: true } },
          },
        },
      },
    });
    let outstanding = new Prisma.Decimal(0);
    let unpaidCount = 0;
    for (const r of rows) {
      const a = collectionAmounts(
        r.collection?.expectedAmount ?? null,
        r.collection?.payments ?? [],
        !!r.collection?.reapprovedAt,
      );
      if (a.outstanding) outstanding = outstanding.plus(a.outstanding);
      if (a.status === 'UNPAID' || a.status === 'PARTIAL') unpaidCount++;
    }
    return {
      outstanding: outstanding.toFixed(3),
      unpaidCount,
      needsReviewCount: rows.filter((r) => r.needsReview).length,
    };
  }
}
