import { COUNTED_PARTICIPANTS } from '../exchange/exchange.service';
import { Injectable } from '@nestjs/common';
import {
  ApprovalStatus,
  Prisma,
  Role,
  TransactionStatus,
} from '@prisma/client';
import { ApprovalsService } from '../approvals/approvals.service';
import { BudgetService } from '../budget/budget.service';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { addDays, parseDateOnly, todayIn } from '../common/dates';
import { staleUntil } from '../dashboard/dashboard-summary';
import { streamDateOf } from '../exchange/list-filters';
import { collectionAmounts } from '../exchange/payment-status';
import { NationalCommitteeService } from '../national-committee/national-committee.service';
import { PrismaService } from '../prisma/prisma.service';
import { SyncConflictsService } from '../sync-conflicts/sync-conflicts.service';
import { TodosService } from '../todos/todos.service';
import { TreasuryService } from '../treasury/treasury.service';
import {
  buildNotifications,
  EXCHANGE_OVERDUE_DAYS,
  NotificationInput,
} from './rules';

/** Contracts are asked about for participants of the last this-many days only. */
const CONTRACT_WINDOW_DAYS = 90;
const DECIDED_DAYS = 7;

const sum = (rows: { amount: string }[]) =>
  rows.reduce((s, r) => s.plus(r.amount), new Prisma.Decimal(0)).toFixed(3);

/** Gathers the figures the rules need. Read-only: never writes anything. */
@Injectable()
export class NotificationsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly clock: Clock,
    private readonly approvals: ApprovalsService,
    private readonly nc: NationalCommitteeService,
    private readonly todos: TodosService,
    private readonly treasury: TreasuryService,
    private readonly budgets: BudgetService,
    private readonly conflicts: SyncConflictsService,
  ) {}

  async list(user: AuthUser) {
    const input = await this.input(user);
    const items = buildNotifications(input);
    return {
      items,
      count: items.length,
      urgent: items.filter((n) => n.severity !== 'info').length,
    };
  }

  private async input(user: AuthUser): Promise<NotificationInput> {
    const now = this.clock.now();
    const today = todayIn(now);
    const isVp = user.role === Role.VP_FINANCE;
    const until = parseDateOnly(staleUntil(today));

    const budget = await this.budgets.current();
    const openConflicts =
      user.role === Role.VIEWER ? 0 : await this.conflicts.countOpen(user);
    const [waiting, decided, nc, todos, exchange, positions, stale] =
      await Promise.all([
        isVp ? this.approvals.countPending() : Promise.resolve(0),
        user.role === Role.FINANCE_MANAGER
          ? this.prisma.approvalRequest.findMany({
              where: {
                requestedById: user.id,
                status: {
                  in: [ApprovalStatus.APPROVED, ApprovalStatus.REJECTED],
                },
                decidedAt: {
                  gte: new Date(now.getTime() - DECIDED_DAYS * 864e5),
                },
              },
              orderBy: { decidedAt: 'desc' },
              take: 20,
            })
          : Promise.resolve([]),
        this.nc.openMonths(),
        user.role === Role.VIEWER
          ? Promise.resolve([])
          : this.todos.open(user.id),
        this.exchangeFigures(today),
        this.treasury.memberPositions(),
        this.prisma.financialEvent.groupBy({
          by: ['status'],
          where: {
            status: {
              in: [TransactionStatus.DRAFT, TransactionStatus.PENDING],
            },
            date: { lte: until },
          },
          _count: { _all: true },
        }),
      ]);
    const staleCount = (s: TransactionStatus) =>
      stale.find((g) => g.status === s)?._count._all ?? 0;

    return {
      today,
      isVp,
      approvalsWaiting: waiting,
      openConflicts,
      decided: decided.map((d) => ({
        id: d.id,
        status: d.status as 'APPROVED' | 'REJECTED',
        summary: d.summary,
        note: d.note,
      })),
      nc,
      todos,
      exchange,
      members: {
        heldCount: positions.memberHeldFunds.length,
        heldTotal: sum(positions.memberHeldFunds),
        advancesCount: positions.memberAdvances.length,
        advancesTotal: sum(positions.memberAdvances),
      },
      staleDrafts: staleCount(TransactionStatus.DRAFT),
      stalePending: staleCount(TransactionStatus.PENDING),
      budget: budget && {
        semester: budget.semester.label,
        advice: budget.advice,
      },
    };
  }

  private async exchangeFigures(today: string) {
    const rows = await this.prisma.exchangeParticipant.findMany({
      // V35: the OGX forecast (accepted, not approved) is not owed yet.
      where: COUNTED_PARTICIPANTS,
      select: {
        id: true,
        direction: true,
        category: true,
        dateApproved: true,
        dateRealized: true,
        fullName: true,
        collection: {
          select: {
            expectedAmount: true,
            contractSigned: true,
            reapprovedAt: true,
            reportedToNc: true,
            payments: { select: { amount: true, reversedAt: true } },
          },
        },
      },
    });
    const overdueBefore = addDays(today, -EXCHANGE_OVERDUE_DAYS);
    const contractFrom = addDays(today, -CONTRACT_WINDOW_DAYS);
    let overdueCount = 0;
    let overdueTotal = new Prisma.Decimal(0);
    let partialCount = 0;
    let contractMissingCount = 0;
    const notReportedToNc: { id: string; fullName: string }[] = [];
    for (const r of rows) {
      if (!r.collection) continue;
      const reapproved = r.collection.reapprovedAt !== null;
      // V22: stays until Finance says the National Committee was told.
      if (reapproved && !r.collection.reportedToNc)
        notReportedToNc.push({ id: r.id, fullName: r.fullName });
      const day = streamDateOf(r)?.toISOString().slice(0, 10) ?? null;
      const a = collectionAmounts(
        r.collection.expectedAmount,
        r.collection.payments,
        reapproved,
      );
      if (a.status === 'PARTIAL') partialCount++;
      if (
        (a.status === 'UNPAID' || a.status === 'PARTIAL') &&
        day !== null &&
        day <= overdueBefore
      ) {
        overdueCount++;
        overdueTotal = overdueTotal.plus(a.outstanding ?? 0);
      }
      if (
        !reapproved &&
        r.collection.contractSigned === null &&
        day !== null &&
        day >= contractFrom
      )
        contractMissingCount++;
    }
    return {
      overdueCount,
      overdueTotal: overdueTotal.toFixed(3),
      partialCount,
      contractMissingCount,
      notReportedToNc,
    };
  }
}
