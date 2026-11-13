import { Injectable, NotFoundException } from '@nestjs/common';
import {
  AccountClassification,
  JournalSourceType,
  MovementNature,
  MovementType as M,
  PaymentSource as S,
  Prisma,
  TransactionStatus,
  TransactionType as T,
} from '@prisma/client';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly, todayIn } from '../common/dates';
import { LedgerService } from '../ledger/ledger.service';
import { PrismaService } from '../prisma/prisma.service';
import { remainingToReimburse } from '../treasury/reimbursements';
import {
  balanceEffects,
  classifyHistoryRow,
  historySettlement,
  Settlement,
  PERSON_BALANCE_KEYS,
  PersonBalanceKey,
  PersonBalanceName,
} from './statement-rows';

const ZERO = new Prisma.Decimal(0);
const fx = (d: Prisma.Decimal) => d.toFixed(3);
const sum = (values: Prisma.Decimal[]) =>
  values.reduce((s, v) => s.plus(v), ZERO);

export interface StatementPeriod {
  /** Inclusive start of the period for flows and history; omitted = since the beginning. */
  dateFrom?: string;
  /** Inclusive end; balances are "as of" this date. Default: today (Tunis). */
  dateTo?: string;
}

type Balances = Record<PersonBalanceName, Prisma.Decimal>;

/**
 * Spec §5.1: a person's financial statement.
 * - Balances come ONLY from journal lines tagged with this person (control accounts).
 * - Flows and items come from linked records: DONE transactions and non-reversed movements.
 * - Owed TO the LC and owed BY the LC are always shown separately, never netted.
 * Nothing here can be written: there is no way to set a balance by hand.
 */
@Injectable()
export class PersonStatementService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly clock: Clock,
  ) {}

  /** The 4 person balances as of a date, straight from the journal. */
  async balances(personId: string, asOf?: string): Promise<Balances> {
    const to = asOf ? parseDateOnly(asOf) : undefined;
    const entries = await Promise.all(
      (Object.keys(PERSON_BALANCE_KEYS) as PersonBalanceKey[]).map(
        async (key) =>
          [
            PERSON_BALANCE_KEYS[key],
            await this.ledger.accountBalance(key, { personId, to }),
          ] as const,
      ),
    );
    return Object.fromEntries(entries) as Balances;
  }

  /** Owed to / owed by the LC, as two separate objects with their breakdowns. */
  position(b: Balances) {
    return {
      owedToLc: {
        total: fx(b.memberHeldFunds.plus(b.advancesOutstanding)),
        memberHeldFunds: fx(b.memberHeldFunds),
        advancesOutstanding: fx(b.advancesOutstanding),
      },
      owedByLc: {
        total: fx(b.owedForPersonalExpenses.plus(b.loanOwedByLc)),
        personalExpenses: fx(b.owedForPersonalExpenses),
        loans: fx(b.loanOwedByLc),
      },
    };
  }

  /** Personal-funds expenses with what was reimbursed and what remains (all time, up to `asOf`). */
  async personalExpenseItems(personId: string, asOf?: string) {
    const expenses = await this.prisma.financialEvent.findMany({
      where: {
        memberId: personId,
        type: T.EXPENSE,
        paymentSource: S.PERSONAL_FUNDS,
        status: TransactionStatus.DONE,
        date: asOf ? { lte: parseDateOnly(asOf) } : undefined,
      },
      include: {
        account: { select: { name: true } },
        _count: { select: { attachments: true } },
        reimbursementAllocations: {
          include: {
            movement: { select: { id: true, date: true, reversedAt: true } },
          },
        },
      },
      orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
    });

    return expenses.map((e) => {
      const remaining = remainingToReimburse(e);
      const reimbursed = e.amount.minus(remaining);
      return {
        transactionId: e.id,
        date: formatDateOnly(e.date),
        account: e.account.name,
        description: e.description,
        amount: fx(e.amount),
        reimbursed: fx(reimbursed),
        remaining: fx(remaining),
        status: remaining.isZero()
          ? 'SETTLED'
          : reimbursed.isZero()
            ? 'UNSETTLED'
            : 'PARTIAL',
        hasProof: e._count.attachments > 0,
        reimbursements: e.reimbursementAllocations
          .filter((a) => a.movement.reversedAt === null)
          .map((a) => ({
            movementId: a.movement.id,
            date: formatDateOnly(a.movement.date),
            amount: fx(a.amount),
          })),
      };
    });
  }

  async statement(personId: string, period: StatementPeriod) {
    const person = await this.prisma.person.findUnique({
      where: { id: personId },
    });
    if (!person) throw new NotFoundException('Person not found');

    const asOf = period.dateTo ?? todayIn(this.clock.now());
    const range = {
      gte: period.dateFrom ? parseDateOnly(period.dateFrom) : undefined,
      lte: parseDateOnly(asOf),
    };

    const done = { status: TransactionStatus.DONE, date: range };
    // Flows in the period, summed in SQL (never by loading every record).
    const exchangeLive = { reversedAt: null, date: range };
    const [
      balances,
      items,
      asCounterparty,
      asMember,
      movements,
      contra,
      exchangePaid,
      exchangeCollected,
    ] = await Promise.all([
      this.balances(personId, asOf),
      this.personalExpenseItems(personId, asOf),
      // Payer / payee, but not also the member on the same record.
      this.prisma.financialEvent.groupBy({
        by: ['type', 'paymentSource', 'accountId'],
        where: {
          ...done,
          counterpartyId: personId,
          OR: [{ memberId: null }, { memberId: { not: personId } }],
        },
        _sum: { amount: true },
      }),
      this.prisma.financialEvent.groupBy({
        by: ['type', 'paymentSource', 'accountId'],
        where: { ...done, memberId: personId },
        _sum: { amount: true },
      }),
      this.prisma.paymentMovement.groupBy({
        by: ['type', 'nature'],
        where: { personId, reversedAt: null, date: range },
        _sum: { amount: true },
      }),
      this.prisma.chartOfAccount.findMany({
        where: { classification: AccountClassification.CONTRA_REVENUE },
        select: { id: true },
      }),
      // Exchange payments (P7): as the participant who paid, but not also the collector.
      this.prisma.exchangePayment.aggregate({
        where: {
          ...exchangeLive,
          collection: { participant: { personId } },
          OR: [
            { collectedByMemberId: null },
            { collectedByMemberId: { not: personId } },
          ],
        },
        _sum: { amount: true },
      }),
      // ...and as the member who collected the cash.
      this.prisma.exchangePayment.aggregate({
        where: { ...exchangeLive, collectedByMemberId: personId },
        _sum: { amount: true },
      }),
    ]);

    type EventGroup = (typeof asMember)[number];
    const contraIds = new Set(contra.map((a) => a.id));
    const isRefund = (g: EventGroup) => contraIds.has(g.accountId);
    const ev = (groups: EventGroup[], pred: (g: EventGroup) => boolean) =>
      sum(groups.filter(pred).map((g) => g._sum.amount ?? ZERO));
    const mv = (type: M, nature?: MovementNature) =>
      sum(
        movements
          .filter(
            (m) =>
              m.type === type && (nature === undefined || m.nature === nature),
          )
          .map((m) => m._sum.amount ?? ZERO),
      );

    const payments = ev(
      asCounterparty,
      (g) => g.type === T.INCOME && !isRefund(g),
    ).plus(exchangePaid._sum.amount ?? ZERO);
    const loansGiven = mv(M.DEPOSIT, MovementNature.LOAN);
    const asPayee = ev(asCounterparty, (g) => g.type === T.EXPENSE);
    const refunds = ev(
      asCounterparty,
      (g) => g.type === T.INCOME && isRefund(g),
    );
    const reimbursements = mv(M.MEMBER_REIMBURSEMENT);
    const advances = mv(M.ADVANCE_TO_MEMBER);
    const loanRepayments = mv(M.WITHDRAWAL, MovementNature.LOAN);
    const expenseFrom = (source: S) =>
      ev(asMember, (g) => g.type === T.EXPENSE && g.paymentSource === source);

    const unsettled = items.filter((i) => i.status !== 'SETTLED');
    const openBalances = [
      {
        kind: 'MEMBER_HELD_FUNDS',
        label: 'LC money held, pending handover',
        amount: balances.memberHeldFunds,
      },
      {
        kind: 'ADVANCE_OUTSTANDING',
        label: 'Advance not yet spent or returned',
        amount: balances.advancesOutstanding,
      },
      {
        kind: 'LOAN_OWED_BY_LC',
        label: 'Loan the LC must repay',
        amount: balances.loanOwedByLc,
      },
    ]
      .filter((b) => !b.amount.isZero())
      .map((b) => ({ ...b, amount: fx(b.amount) }));

    return {
      person: {
        id: person.id,
        type: person.type,
        fullName: person.fullName,
        isActive: person.isActive,
      },
      period: { dateFrom: period.dateFrom ?? null, dateTo: asOf },
      paidToLc: {
        total: fx(payments.plus(loansGiven)),
        payments: fx(payments),
        loansGiven: fx(loansGiven),
      },
      receivedFromLc: {
        total: fx(
          sum([asPayee, refunds, reimbursements, advances, loanRepayments]),
        ),
        asPayee: fx(asPayee),
        refunds: fx(refunds),
        reimbursements: fx(reimbursements),
        advances: fx(advances),
        loanRepayments: fx(loanRepayments),
      },
      paidPersonally: fx(expenseFrom(S.PERSONAL_FUNDS)),
      spentForLc: {
        fromHeldFunds: fx(expenseFrom(S.MEMBER_HELD)),
        fromAdvance: fx(expenseFrom(S.MEMBER_ADVANCE)),
      },
      collectedForLc: fx(
        ev(asMember, (g) => g.type === T.INCOME && !isRefund(g)).plus(
          exchangeCollected._sum.amount ?? ZERO,
        ),
      ),
      handedOver: fx(mv(M.MEMBER_HANDOVER)),
      advancesReturned: fx(mv(M.ADVANCE_RETURN)),
      // ── Balances as of dateTo (journal only) ──
      memberHeldFunds: fx(balances.memberHeldFunds),
      advancesOutstanding: fx(balances.advancesOutstanding),
      ...this.position(balances),
      items: {
        unsettled: [...unsettled, ...openBalances],
        settled: items.filter((i) => i.status === 'SETTLED'),
      },
      history: await this.history(personId, range, {
        balances,
        expenseStatus: new Map(
          items.map((i) => [i.transactionId, i.status as Settlement]),
        ),
      }),
    };
  }

  /** Every journal entry linked to the person in the range, oldest first. */
  private async history(
    personId: string,
    range: { gte?: Date; lte: Date },
    open: { balances: Balances; expenseStatus: Map<string, Settlement> },
  ) {
    // Linked records of any status: a VOIDED transaction still shows its posting and reversal.
    const [events, movements, exchangePayments] = await Promise.all([
      this.prisma.financialEvent.findMany({
        where: { OR: [{ counterpartyId: personId }, { memberId: personId }] },
        select: {
          id: true,
          type: true,
          paymentSource: true,
          counterpartyId: true,
          memberId: true,
          account: { select: { name: true, classification: true } },
          _count: { select: { attachments: true } },
        },
      }),
      this.prisma.paymentMovement.findMany({
        where: { personId },
        select: {
          id: true,
          type: true,
          nature: true,
          _count: { select: { attachments: true } },
        },
      }),
      this.prisma.exchangePayment.findMany({
        where: {
          OR: [
            { collection: { participant: { personId } } },
            { collectedByMemberId: personId },
          ],
        },
        select: {
          id: true,
          collectedByMemberId: true,
          collection: { select: { participantId: true } },
          _count: { select: { attachments: true } },
        },
      }),
    ]);
    const exchangeById = new Map(exchangePayments.map((p) => [p.id, p]));
    const eventById = new Map(events.map((e) => [e.id, e]));
    const movementById = new Map(movements.map((m) => [m.id, m]));

    const entries = await this.prisma.journalEntry.findMany({
      where: {
        entryDate: range,
        OR: [
          { lines: { some: { personId } } },
          {
            sourceType: JournalSourceType.FINANCIAL_EVENT,
            sourceId: { in: [...eventById.keys()] },
          },
          {
            sourceType: JournalSourceType.PAYMENT_MOVEMENT,
            sourceId: { in: [...movementById.keys()] },
          },
          {
            sourceType: JournalSourceType.EXCHANGE_PAYMENT,
            sourceId: { in: [...exchangeById.keys()] },
          },
        ],
      },
      include: {
        lines: {
          include: {
            account: {
              select: {
                name: true,
                systemKey: true,
                normalBalance: true,
                classification: true,
              },
            },
          },
        },
      },
      orderBy: [{ entryDate: 'asc' }, { createdAt: 'asc' }],
    });

    return entries.map((entry) => {
      const event =
        entry.sourceType === JournalSourceType.FINANCIAL_EVENT
          ? eventById.get(entry.sourceId)
          : undefined;
      const movement =
        entry.sourceType === JournalSourceType.PAYMENT_MOVEMENT
          ? movementById.get(entry.sourceId)
          : undefined;
      const exchange =
        entry.sourceType === JournalSourceType.EXCHANGE_PAYMENT
          ? exchangeById.get(entry.sourceId)
          : undefined;
      const { kind, role } = classifyHistoryRow(
        event
          ? {
              kind: 'transaction',
              type: event.type,
              paymentSource: event.paymentSource,
              isRefund:
                event.account.classification ===
                AccountClassification.CONTRA_REVENUE,
              isCounterparty: event.counterpartyId === personId,
              isMember: event.memberId === personId,
            }
          : movement
            ? { kind: 'movement', type: movement.type, nature: movement.nature }
            : exchange
              ? {
                  kind: 'exchange_payment',
                  isMember: exchange.collectedByMemberId === personId,
                }
              : { kind: 'other' },
      );
      // The Chart of Accounts category is the P&L account of the entry, if any (transfers have none).
      const category =
        entry.lines.find(
          (l) =>
            l.account.classification !== AccountClassification.ASSET_CASH &&
            l.account.classification !== AccountClassification.CONTROL,
        )?.account.name ?? null;
      return {
        date: formatDateOnly(entry.entryDate),
        entryId: entry.id,
        sourceType: entry.sourceType,
        sourceId: entry.sourceId,
        // Exchange payments open their participant in Operations (VP §10).
        participantId: exchange?.collection.participantId ?? null,
        isReversal: entry.reversesEntryId !== null,
        description: entry.description,
        kind,
        role,
        category,
        amount: fx(sum(entry.lines.map((l) => l.debit))),
        effect: balanceEffects(entry.lines, personId),
        settlement: historySettlement(kind, {
          balances: open.balances,
          personalExpenseStatus: open.expenseStatus.get(entry.sourceId),
        }),
        hasProof:
          (event?._count.attachments ??
            movement?._count.attachments ??
            exchange?._count.attachments ??
            0) > 0,
      };
    });
  }
}
