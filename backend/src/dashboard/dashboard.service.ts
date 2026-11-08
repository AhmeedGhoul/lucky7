import { Injectable } from '@nestjs/common';
import {
  Prisma,
  ReconciliationStatus,
  TransactionStatus,
} from '@prisma/client';
import { Clock } from '../common/clock';
import { parseDateOnly, todayIn } from '../common/dates';
import { collectionAmounts } from '../exchange/payment-status';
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
  ) {}

  async summary() {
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

    return {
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
    };
  }

  /** Exchange amounts due (R11). Never posted: payments reach the P&L only through their journal entries. */
  private async exchangeSummary() {
    const rows = await this.prisma.exchangeParticipant.findMany({
      select: {
        needsReview: true,
        collection: {
          select: {
            expectedAmount: true,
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
