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

    const [balances, items, events, movements] = await Promise.all([
      this.balances(personId, asOf),
      this.personalExpenseItems(personId, asOf),
      this.prisma.financialEvent.findMany({
        where: {
          OR: [{ counterpartyId: personId }, { memberId: personId }],
          status: TransactionStatus.DONE,
          date: range,
        },
        include: { account: { select: { classification: true } } },
      }),
      this.prisma.paymentMovement.findMany({
        where: { personId, reversedAt: null, date: range },
      }),
    ]);

    // ── Flows in the period (linked records) ──
    const ev = (pred: (e: (typeof events)[number]) => boolean) =>
      sum(events.filter(pred).map((e) => e.amount));
    const mv = (type: M, nature?: MovementNature) =>
      sum(
        movements
          .filter(
            (m) =>
              m.type === type && (nature === undefined || m.nature === nature),
          )
          .map((m) => m.amount),
      );
    const isRefund = (e: (typeof events)[number]) =>
      e.account.classification === AccountClassification.CONTRA_REVENUE;
    const asCounterparty = (e: (typeof events)[number]) =>
      e.counterpartyId === personId && e.memberId !== personId;
    const asMember = (e: (typeof events)[number]) => e.memberId === personId;

    const payments = ev(
      (e) => asCounterparty(e) && e.type === T.INCOME && !isRefund(e),
    );
    const loansGiven = mv(M.DEPOSIT, MovementNature.LOAN);
    const asPayee = ev((e) => asCounterparty(e) && e.type === T.EXPENSE);
    const refunds = ev(
      (e) => asCounterparty(e) && e.type === T.INCOME && isRefund(e),
    );
    const reimbursements = mv(M.MEMBER_REIMBURSEMENT);
    const advances = mv(M.ADVANCE_TO_MEMBER);
    const loanRepayments = mv(M.WITHDRAWAL, MovementNature.LOAN);
    const expenseFrom = (source: S) =>
      ev(
        (e) =>
          asMember(e) && e.type === T.EXPENSE && e.paymentSource === source,
      );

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
        ev((e) => asMember(e) && e.type === T.INCOME && !isRefund(e)),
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
      history: await this.history(personId, range),
    };
  }

  /** Every journal entry linked to the person in the range, oldest first. */
  private async history(personId: string, range: { gte?: Date; lte: Date }) {
    // Linked records of any status: a VOIDED transaction still shows its posting and reversal.
    const [events, movements] = await Promise.all([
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
    ]);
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
        isReversal: entry.reversesEntryId !== null,
        description: entry.description,
        kind,
        role,
        category,
        amount: fx(sum(entry.lines.map((l) => l.debit))),
        effect: balanceEffects(entry.lines, personId),
        hasProof:
          (event?._count.attachments ?? movement?._count.attachments ?? 0) > 0,
      };
    });
  }
}
