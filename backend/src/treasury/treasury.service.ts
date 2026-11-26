import { isUniqueViolation } from '../common/prisma-errors';
import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  JournalSourceType,
  MovementNature,
  MovementType as M,
  PaymentSource,
  PersonType,
  Prisma,
  Role,
  TransactionStatus,
  TransactionType,
} from '@prisma/client';
import { ConfigService } from '@nestjs/config';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import {
  addDays,
  DateRange,
  formatDateOnly,
  parseDateOnly,
  periodRange,
  todayIn,
} from '../common/dates';
import { termLabel, termRange, termStartYear } from '../budget/term';
import { LedgerService } from '../ledger/ledger.service';
import { toPositions } from './member-positions';
import { movementActivity } from './activity';
import type { LineInput } from '../ledger/ledger.validation';
import {
  CursorKey,
  CursorQueryDto,
  decodeCursor,
  journalLineKey,
  journalLineOrder,
  journalLineOrderDesc,
  journalLinesBefore,
  journalLinesAfter,
  journalLinesUpTo,
  toPage,
} from '../common/pagination';
import {
  exchangeParticipantIds,
  participantIdOf,
} from '../exchange/participant-links';
import { PrismaService } from '../prisma/prisma.service';
import {
  AdvanceDto,
  AdvanceReturnDto,
  DepositDto,
  HandoverDto,
  HistoryQueryDto,
  OpeningBalanceDto,
  ReimbursementDto,
  TransferDto,
  WithdrawalDto,
  TermOpeningDto,
} from './dto/treasury.dto';
import { LOCATION_LABELS, LOCATIONS, type TreasuryLocation } from './locations';
import { buildMovementLines, type MovementAccounts } from './movement-posting';
import { assertDepositLocation } from './treasury-rules';
import {
  assertNoPnlLines,
  loadMovementAccounts,
  locationOf,
} from './treasury-accounts';
import { assertActivePerson } from '../people/person-rules';
import { PersonStatementService } from '../people/person-statement.service';
import { remainingToReimburse } from './reimbursements';
import { TreasuryGuard } from './treasury-guard';

const ENTITY = 'PaymentMovement';
const ZERO = new Prisma.Decimal(0);

export interface Actor {
  user: AuthUser;
  ip: string | null;
}

/** A movement about to be recorded. */
interface NewMovement {
  type: M;
  nature?: MovementNature;
  amount: Prisma.Decimal;
  date: string;
  from?: TreasuryLocation;
  to?: TreasuryLocation;
  personId?: string;
  description?: string | null;
}

interface Prepared {
  movement: NewMovement;
  allocations?: { financialEventId: string; amount: Prisma.Decimal }[];
}

const movementInclude = {
  fromAccount: { select: { systemKey: true } },
  toAccount: { select: { systemKey: true } },
  person: { select: { id: true, fullName: true, type: true } },
  createdBy: { select: { id: true, fullName: true } },
  allocations: { select: { financialEventId: true, amount: true } },
} satisfies Prisma.PaymentMovementInclude;
type MovementRow = Prisma.PaymentMovementGetPayload<{
  include: typeof movementInclude;
}>;

export function toMovementView(row: MovementRow) {
  const fromLocation = locationOf(row.fromAccount);
  const toLocation = locationOf(row.toAccount);
  return {
    id: row.id,
    type: row.type,
    // V14: cash deposit / cash withdrawal / bank transfer, in the Treasury tab's words.
    activity: movementActivity(row.type, fromLocation, toLocation),
    nature: row.nature,
    amount: row.amount.toFixed(3),
    date: formatDateOnly(row.date),
    fromLocation,
    toLocation,
    person: row.person,
    description: row.description,
    reversed: row.reversedAt !== null,
    reversedAt: row.reversedAt,
    allocations: row.allocations.map((a) => ({
      transactionId: a.financialEventId,
      amount: a.amount.toFixed(3),
    })),
    createdBy: row.createdBy,
    createdAt: row.createdAt,
  };
}
export type MovementView = ReturnType<typeof toMovementView>;

/**
 * Treasury operations (spec §5.2–5.4, §6.1–6.2). Every operation:
 * 1. builds its journal lines (none of them on a P&L account — checked),
 * 2. checks no guarded balance goes negative (TreasuryGuard, under a lock),
 * 3. saves the movement, posts ONE journal entry and an audit row — all in one DB transaction.
 */
@Injectable()
export class TreasuryService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly guard: TreasuryGuard,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    private readonly statements: PersonStatementService,
    private readonly config: ConfigService,
  ) {}

  // ───────────────────────── Operations ─────────────────────────

  transfer(dto: TransferDto, actor: Actor): Promise<MovementView> {
    if (dto.fromLocation === dto.toLocation) {
      throw new BadRequestException('A transfer needs two different locations');
    }
    return this.record(actor, () =>
      Promise.resolve({
        movement: {
          type: M.TRANSFER,
          amount: money(dto.amount),
          date: this.dateOr(dto.date),
          from: dto.fromLocation,
          to: dto.toLocation,
          description: dto.description,
        },
      }),
    );
  }

  deposit(dto: DepositDto, actor: Actor): Promise<MovementView> {
    if (dto.nature === 'REVENUE') {
      throw new BadRequestException(
        'A revenue deposit is income: record it in the transaction book (POST /transactions)',
      );
    }
    return this.depositOrWithdrawal('in', dto, actor);
  }

  withdrawal(dto: WithdrawalDto, actor: Actor): Promise<MovementView> {
    if (dto.nature === 'EXPENSE') {
      throw new BadRequestException(
        'A withdrawal that pays an expense is an expense: record it in the transaction book (POST /transactions)',
      );
    }
    return this.depositOrWithdrawal('out', dto, actor);
  }

  handover(dto: HandoverDto, actor: Actor): Promise<MovementView> {
    return this.record(actor, async (tx) => {
      await this.assertMember(tx, dto.memberId);
      return {
        movement: {
          type: M.MEMBER_HANDOVER,
          amount: money(dto.amount),
          date: this.dateOr(dto.date),
          to: dto.toLocation,
          personId: dto.memberId,
          description: dto.description,
        },
      };
    });
  }

  advance(dto: AdvanceDto, actor: Actor): Promise<MovementView> {
    return this.record(actor, async (tx) => {
      await this.assertMember(tx, dto.memberId);
      return {
        movement: {
          type: M.ADVANCE_TO_MEMBER,
          amount: money(dto.amount),
          date: this.dateOr(dto.date),
          from: dto.fromLocation,
          personId: dto.memberId,
          description: dto.description,
        },
      };
    });
  }

  advanceReturn(dto: AdvanceReturnDto, actor: Actor): Promise<MovementView> {
    return this.record(actor, async (tx) => {
      await this.assertMember(tx, dto.memberId);
      return {
        movement: {
          type: M.ADVANCE_RETURN,
          amount: money(dto.amount),
          date: this.dateOr(dto.date),
          to: dto.toLocation,
          personId: dto.memberId,
          description: dto.description,
        },
      };
    });
  }

  /** VP only (enforced in the controller). Once per location, unless the previous one is reversed. */
  openingBalance(dto: OpeningBalanceDto, actor: Actor): Promise<MovementView> {
    return this.record(actor, () =>
      Promise.resolve({
        movement: {
          type: M.OPENING_BALANCE,
          amount: money(dto.amount),
          date: this.dateOr(dto.date),
          to: dto.location,
          description:
            dto.description ??
            `Opening balance ${LOCATION_LABELS[dto.location]}`,
        },
      }),
    );
  }

  /**
   * Reimburses a member for expenses they paid personally (spec §5.2 step 5).
   * Must link to the original expense(s); each can be reimbursed partly, never more than owed.
   */
  reimbursement(dto: ReimbursementDto, actor: Actor): Promise<MovementView> {
    return this.record(actor, async (tx, accounts) => {
      await this.assertMember(tx, dto.memberId);
      // Lock this member's "owed" balance first, so two reimbursements of the same expense
      // can't both see it as unpaid.
      await this.guard.lock(
        tx,
        TreasuryGuard.memberKey(accounts.OWED_TO_MEMBERS, dto.memberId),
      );

      const ids = dto.expenses.map((e) => e.transactionId);
      if (new Set(ids).size !== ids.length) {
        throw new BadRequestException(
          'Each expense can appear only once in a reimbursement',
        );
      }
      // Row-lock the expenses: a concurrent reversal (DONE -> VOIDED) must finish before we read
      // their status, or we could reimburse an expense that is being cancelled.
      await tx.$queryRaw`SELECT id FROM financial_events WHERE id IN (${Prisma.join(ids.map((i) => Prisma.sql`${i}::uuid`))}) FOR UPDATE`;
      const events = await tx.financialEvent.findMany({
        where: { id: { in: ids } },
        include: {
          reimbursementAllocations: {
            include: { movement: { select: { reversedAt: true } } },
          },
        },
      });
      const byId = new Map(events.map((e) => [e.id, e]));

      const problems: string[] = [];
      const allocations: {
        financialEventId: string;
        amount: Prisma.Decimal;
      }[] = [];
      for (const req of dto.expenses) {
        const e = byId.get(req.transactionId);
        const label = `Transaction ${req.transactionId}`;
        if (!e) {
          problems.push(`${label} does not exist`);
          continue;
        }
        if (
          e.type !== TransactionType.EXPENSE ||
          e.paymentSource !== PaymentSource.PERSONAL_FUNDS
        ) {
          problems.push(`${label} is not an expense paid from personal funds`);
          continue;
        }
        if (e.status !== TransactionStatus.DONE) {
          problems.push(
            `${label} is ${e.status}; only Done expenses can be reimbursed`,
          );
          continue;
        }
        if (e.memberId !== dto.memberId) {
          problems.push(`${label} was paid by another member`);
          continue;
        }
        const remaining = remainingToReimburse(e);
        if (remaining.lessThanOrEqualTo(0)) {
          problems.push(`${label} is already fully reimbursed`);
          continue;
        }
        const amount = req.amount ? money(req.amount) : remaining;
        if (amount.greaterThan(remaining)) {
          problems.push(
            `${label}: ${amount.toFixed(3)} is more than the ${remaining.toFixed(3)} still owed`,
          );
          continue;
        }
        allocations.push({ financialEventId: e.id, amount });
      }
      if (problems.length > 0)
        throw new BadRequestException({ message: problems });

      return {
        movement: {
          type: M.MEMBER_REIMBURSEMENT,
          amount: allocations.reduce((s, a) => s.plus(a.amount), ZERO),
          date: this.dateOr(dto.date),
          from: dto.fromLocation,
          personId: dto.memberId,
          description: dto.description,
        },
        allocations,
      };
    });
  }

  /** Cancels a movement with a reversal entry. Refused if it would overdraw a balance. */
  async reverseMovement(
    id: string,
    reason: string,
    actor: Actor,
  ): Promise<MovementView> {
    const existing = await this.prisma.paymentMovement.findUnique({
      where: { id },
    });
    if (!existing) throw new NotFoundException('Movement not found');
    if (existing.reversedAt)
      throw new ConflictException('This movement has already been reversed');
    if (
      (existing.type === M.OPENING_BALANCE ||
        existing.type === M.TERM_OPENING) &&
      actor.user.role !== Role.VP_FINANCE
    ) {
      throw new ForbiddenException(
        'Only VP Finance can reverse an opening balance',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const { count } = await tx.paymentMovement.updateMany({
        where: { id, reversedAt: null },
        data: { reversedAt: new Date() },
      });
      if (count === 0)
        throw new ConflictException('This movement has already been reversed');

      const entry = await tx.journalEntry.findFirstOrThrow({
        where: {
          sourceType: JournalSourceType.PAYMENT_MOVEMENT,
          sourceId: id,
          reversesEntryId: null,
        },
        include: { lines: true },
      });
      const reversalLines: LineInput[] = entry.lines.map((l) => ({
        accountId: l.accountId,
        personId: l.personId,
        debit: l.credit,
        credit: l.debit,
      }));
      await this.guard.assertNoOverdraw(tx, reversalLines);
      await this.ledger.reverseEntry(entry.id, reason, actor.user.id, tx);
      // V42: undoing a new term's starting value lets the VP decide again.
      if (existing.type === M.TERM_OPENING)
        await tx.termOpening.deleteMany({ where: { movementId: id } });

      const row = await tx.paymentMovement.findUniqueOrThrow({
        where: { id },
        include: movementInclude,
      });
      const view = toMovementView(row);
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action: 'treasury.movement_reversed',
          before: redact({ ...view, reversed: false, reversedAt: null }),
          after: redact({ ...view, reason }),
        },
        tx,
      );
      return view;
    });
  }

  /**
   * V42: when a term starts (1 February), VP Finance decides for each location: KEEP the balance
   * the books carry over, or SET a new starting value. Only the difference posts, dated the first
   * day of the term, against opening balance equity (never P&L). One decision per location per
   * term; reversing the movement (Treasury activity) undoes a SET.
   */
  async setTermOpening(dto: TermOpeningDto, actor: Actor) {
    const startYear = termStartYear(todayIn(this.clock.now()));
    const term = termRange(startYear);
    if (dto.mode === 'SET' && dto.amount === undefined)
      throw new BadRequestException('Give the starting value for the new term');
    if (await this.isFirstTerm(term.from))
      throw new ConflictException(
        'This is the first term in Lucky7: its opening balances already set where each account starts',
      );
    const existing = await this.prisma.termOpening.findUnique({
      where: {
        termStartYear_location: {
          termStartYear: startYear,
          location: dto.location,
        },
      },
    });
    if (existing)
      throw new ConflictException(
        `${LOCATION_LABELS[dto.location]} is already decided for term ${termLabel(startYear)}`,
      );
    const account = await this.prisma.chartOfAccount.findUniqueOrThrow({
      where: { systemKey: dto.location },
    });
    const book = await this.ledger.balanceIn(this.prisma, account, {
      to: parseDateOnly(addDays(term.from, -1)),
    });
    const start = dto.mode === 'SET' ? money(dto.amount!) : book;
    const diff = start.minus(book);
    let movementId: string | null = null;
    if (!diff.isZero()) {
      const view = await this.record(actor, () =>
        Promise.resolve({
          movement: {
            type: M.TERM_OPENING,
            amount: diff.abs(),
            date: term.from,
            ...(diff.isPositive()
              ? { to: dto.location }
              : { from: dto.location }),
            description: `Term ${termLabel(startYear)} starts at ${start.toFixed(3)} TND (books: ${book.toFixed(3)})`,
          },
        }),
      );
      movementId = view.id;
    }
    const row = await this.prisma.termOpening.create({
      data: {
        termStartYear: startYear,
        location: dto.location,
        mode: dto.mode,
        bookAmount: book,
        startAmount: start,
        movementId,
        decidedById: actor.user.id,
      },
    });
    await this.audit.record({
      ...this.auditBase(actor, row.id),
      entityType: 'TermOpening',
      action: 'treasury.term_opening',
      after: {
        term: termLabel(startYear),
        location: dto.location,
        mode: dto.mode,
        book: book.toFixed(3),
        start: start.toFixed(3),
      },
    });
    return this.termStatus();
  }

  /** True when nothing was in the books before [from] (the term Lucky7 started in). */
  private async isFirstTerm(from: string): Promise<boolean> {
    const before = await this.prisma.journalEntry.count({
      where: { entryDate: { lt: parseDateOnly(from) } },
    });
    return before === 0;
  }

  /** V42: the current term and, per location, what the VP chose (or still has to choose). */
  async termStatus() {
    const startYear = termStartYear(todayIn(this.clock.now()));
    const term = termRange(startYear);
    const rows = await this.prisma.termOpening.findMany({
      where: { termStartYear: startYear },
      include: { decidedBy: { select: { id: true, fullName: true } } },
    });
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { systemKey: { in: [...LOCATIONS] } },
    });
    const openings = Object.fromEntries(
      await Promise.all(
        LOCATIONS.map(async (l) => {
          const r = rows.find((x) => x.location === l);
          const account = accounts.find((a) => a.systemKey === l)!;
          const book = await this.ledger.balanceIn(this.prisma, account, {
            to: parseDateOnly(addDays(term.from, -1)),
          });
          return [
            l,
            {
              decided: !!r,
              mode: r?.mode ?? null,
              bookAmount: (r?.bookAmount ?? book).toFixed(3),
              startAmount: r ? r.startAmount.toFixed(3) : null,
              decidedBy: r?.decidedBy ?? null,
              decidedAt: r?.decidedAt ?? null,
            },
          ] as const;
        }),
      ),
    );
    return {
      startYear,
      label: termLabel(startYear),
      from: term.from,
      to: term.to,
      // The term Lucky7 started in: its opening balances already did this job.
      firstTerm: await this.isFirstTerm(term.from),
      previous: {
        startYear: startYear - 1,
        label: termLabel(startYear - 1),
        ...termRange(startYear - 1),
      },
      openings,
    };
  }

  // ───────────────────────── Queries ─────────────────────────

  /**
   * V14: every treasury operation (deposits, withdrawals, transfers, handovers,
   * reimbursements…), newest first, with who recorded it. Each opens its detail and audit trail.
   */
  async activity(query: CursorQueryDto) {
    const rows = await this.prisma.paymentMovement.findMany({
      where: query.cursor ? olderThan(decodeCursor(query.cursor)) : undefined,
      include: movementInclude,
      orderBy: [{ date: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
    });
    return toPage(
      rows,
      query.limit,
      (r) => ({
        date: formatDateOnly(r.date),
        createdAt: r.createdAt.toISOString(),
        id: r.id,
      }),
      toMovementView,
    );
  }

  async balances() {
    const b = async (key: string) =>
      (await this.ledger.accountBalance(key)).toFixed(3);
    const locations = Object.fromEntries(
      await Promise.all(LOCATIONS.map(async (l) => [l, await b(l)] as const)),
    ) as Record<TreasuryLocation, string>;
    const total = LOCATIONS.reduce(
      (s, l) => s.plus(locations[l]),
      ZERO,
    ).toFixed(3);
    return {
      locations,
      treasuryTotal: total,
      // Separate control balances (spec §3.2): never merged into treasury.
      memberHeldFunds: await b('MEMBER_HELD_FUNDS'),
      owedToMembers: await b('OWED_TO_MEMBERS'),
      memberAdvances: await b('MEMBER_ADVANCES'),
      loansPayable: await b('LOANS_PAYABLE'),
      correctionsSuspense: await b('TREASURY_CORRECTIONS'),
      // Which locations already have a live (not reversed) opening balance: it is set once each.
      openingBalanceSet: await this.openingBalanceSet(),
    };
  }

  private async openingBalanceSet(): Promise<
    Record<TreasuryLocation, boolean>
  > {
    const rows = await this.prisma.paymentMovement.findMany({
      where: { type: M.OPENING_BALANCE, reversedAt: null },
      select: { toAccount: { select: { systemKey: true } } },
    });
    const set = new Set(rows.map((r) => locationOf(r.toAccount)));
    return Object.fromEntries(LOCATIONS.map((l) => [l, set.has(l)])) as Record<
      TreasuryLocation,
      boolean
    >;
  }

  /**
   * Per-person breakdown of the three member control balances (spec §3.2):
   * money held by members, amounts owed to members and open advances. Read-only; from journal lines.
   */
  async memberPositions() {
    const keys = {
      memberHeldFunds: 'MEMBER_HELD_FUNDS',
      owedToMembers: 'OWED_TO_MEMBERS',
      memberAdvances: 'MEMBER_ADVANCES',
    } as const;
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { systemKey: { in: Object.values(keys) } },
    });
    const grouped = await Promise.all(
      accounts.map(async (a) => ({
        account: a,
        sums: (
          await this.prisma.journalLine.groupBy({
            by: ['personId'],
            where: { accountId: a.id },
            _sum: { debit: true, credit: true },
          })
        ).map((g) => ({
          personId: g.personId,
          debit: g._sum.debit,
          credit: g._sum.credit,
        })),
      })),
    );
    const ids = [
      ...new Set(
        grouped
          .flatMap((g) => g.sums.map((s) => s.personId))
          .filter((id): id is string => !!id),
      ),
    ];
    const rows = await this.prisma.person.findMany({
      where: { id: { in: ids } },
      select: { id: true, fullName: true, type: true },
    });
    const people = new Map(rows.map((p) => [p.id, p]));
    const of = (key: string) => {
      const g = grouped.find((x) => x.account.systemKey === key);
      return g ? toPositions(g.sums, g.account.normalBalance, people) : [];
    };
    return {
      memberHeldFunds: of(keys.memberHeldFunds),
      owedToMembers: of(keys.owedToMembers),
      memberAdvances: of(keys.memberAdvances),
    };
  }

  /**
   * Journal lines on one location in a date range, oldest first, with a running balance.
   * Cursor-paginated: every total is computed in SQL, so a page never needs the earlier pages.
   */
  async history(location: TreasuryLocation, query: HistoryQueryDto) {
    const range = this.resolveRange(query);
    const cursor = query.cursor ? decodeCursor(query.cursor) : undefined;
    const account = await this.prisma.chartOfAccount.findUniqueOrThrow({
      where: { systemKey: location },
    });
    const inRange: Prisma.JournalLineWhereInput = {
      accountId: account.id,
      entry: {
        entryDate: {
          gte: parseDateOnly(range.from),
          lte: parseDateOnly(range.to),
        },
      },
    };
    // Cash accounts are debit-normal: change = debit − credit.
    const net = async (where: Prisma.JournalLineWhereInput) => {
      const s = await this.prisma.journalLine.aggregate({
        where,
        _sum: { debit: true, credit: true },
      });
      return (s._sum.debit ?? ZERO).minus(s._sum.credit ?? ZERO);
    };

    const desc = query.order === 'desc';
    const [opening, rangeChange, before, lines] = await Promise.all([
      this.ledger.balanceIn(this.prisma, account, {
        to: parseDateOnly(addDays(range.from, -1)),
      }),
      net(inRange),
      // Ascending: what earlier pages showed (up to the cursor). Descending: everything from the
      // cursor on (the newer lines earlier pages showed), taken off the closing balance.
      cursor
        ? net({
            AND: [
              inRange,
              desc
                ? { NOT: journalLinesBefore(cursor) }
                : journalLinesUpTo(cursor),
            ],
          })
        : ZERO,
      this.prisma.journalLine.findMany({
        where: cursor
          ? {
              AND: [
                inRange,
                desc ? journalLinesBefore(cursor) : journalLinesAfter(cursor),
              ],
            }
          : inRange,
        include: { entry: true },
        orderBy: desc ? journalLineOrderDesc : journalLineOrder,
        take: query.limit + 1,
      }),
    ]);

    // Newest first: start from the closing balance and walk back; each row shows the balance
    // right after it.
    let balance = desc
      ? opening.plus(rangeChange).minus(before)
      : opening.plus(before);
    const participants = await exchangeParticipantIds(
      this.prisma,
      lines.map((l) => l.entry),
    );
    const page = toPage(lines, query.limit, journalLineKey, (l) => {
      const change = l.debit.minus(l.credit);
      let shown: Prisma.Decimal;
      if (desc) {
        shown = balance;
        balance = balance.minus(change);
      } else {
        balance = balance.plus(change);
        shown = balance;
      }
      return {
        date: formatDateOnly(l.entry.entryDate),
        description: l.entry.description,
        sourceType: l.entry.sourceType,
        sourceId: l.entry.sourceId,
        // Exchange payments open their participant in Operations (VP §10).
        participantId: participantIdOf(participants, l.entry),
        isReversal: l.entry.reversesEntryId !== null,
        debit: l.debit.toFixed(3),
        credit: l.credit.toFixed(3),
        change: change.toFixed(3),
        balance: shown.toFixed(3),
      };
    });
    return {
      location,
      label: LOCATION_LABELS[location],
      range,
      openingBalance: opening.toFixed(3),
      closingBalance: opening.plus(rangeChange).toFixed(3),
      ...page,
    };
  }

  /**
   * What one person holds / is owed / owes, plus the expenses still waiting for reimbursement.
   * Delegates to the person statement, so both screens always show the same numbers.
   */
  async memberBalances(personId: string) {
    const person = await this.prisma.person.findUnique({
      where: { id: personId },
    });
    if (!person) throw new NotFoundException('Person not found');
    const [b, items] = await Promise.all([
      this.statements.balances(personId),
      this.statements.personalExpenseItems(personId),
    ]);
    return {
      person: { id: person.id, fullName: person.fullName, type: person.type },
      memberHeldFunds: b.memberHeldFunds.toFixed(3),
      owedByLc: b.owedForPersonalExpenses.toFixed(3),
      openAdvance: b.advancesOutstanding.toFixed(3),
      loanOwedByLc: b.loanOwedByLc.toFixed(3),
      unreimbursedExpenses: items
        .filter((i) => i.status !== 'SETTLED')
        .map(
          ({
            transactionId,
            date,
            account,
            description,
            amount,
            reimbursed,
            remaining,
          }) => ({
            transactionId,
            date,
            account,
            description,
            amount,
            reimbursed,
            remaining,
          }),
        ),
    };
  }

  async getMovement(id: string) {
    const row = await this.prisma.paymentMovement.findUnique({
      where: { id },
      include: movementInclude,
    });
    if (!row) throw new NotFoundException('Movement not found');
    const [entries, auditHistory] = await Promise.all([
      this.prisma.journalEntry.findMany({
        where: { sourceType: JournalSourceType.PAYMENT_MOVEMENT, sourceId: id },
        include: {
          lines: {
            include: {
              account: { select: { name: true } },
              person: { select: { fullName: true } },
            },
          },
        },
        orderBy: { createdAt: 'asc' },
      }),
      this.prisma.auditLog.findMany({
        where: { entityType: ENTITY, entityId: id },
        include: { actor: { select: { id: true, fullName: true } } },
        orderBy: { createdAt: 'asc' },
      }),
    ]);
    return {
      ...toMovementView(row),
      journalEntries: entries.map((e) => ({
        id: e.id,
        entryDate: formatDateOnly(e.entryDate),
        description: e.description,
        reversesEntryId: e.reversesEntryId,
        reversalReason: e.reversalReason,
        lines: e.lines.map((l) => ({
          account: l.account.name,
          person: l.person?.fullName ?? null,
          debit: l.debit.toFixed(3),
          credit: l.credit.toFixed(3),
        })),
      })),
      auditHistory: auditHistory.map((a) => ({
        action: a.action,
        actor: a.actor,
        at: a.createdAt,
        after: a.after,
      })),
    };
  }

  // ───────────────────────── Internals ─────────────────────────

  private depositOrWithdrawal(
    direction: 'in' | 'out',
    dto: DepositDto | WithdrawalDto,
    actor: Actor,
  ): Promise<MovementView> {
    const date = this.dateOr(dto.date);
    const amount = money(dto.amount);
    const word = direction === 'in' ? 'deposit' : 'withdrawal';
    assertDepositLocation(
      dto.location,
      this.config.get<boolean>('TREASURY_PETTY_CASH_DEPOSITS_ENABLED', false),
    );

    if (dto.nature === 'TRANSFER') {
      // "A movement of existing LC money is a transfer" (spec §6.2): record it as one.
      if (!dto.counterLocation || dto.counterLocation === dto.location) {
        throw new BadRequestException(
          `A ${word} of nature TRANSFER needs a different counterLocation`,
        );
      }
      const [from, to] =
        direction === 'in'
          ? [dto.counterLocation, dto.location]
          : [dto.location, dto.counterLocation];
      return this.record(actor, () =>
        Promise.resolve({
          movement: {
            type: M.TRANSFER,
            amount,
            date,
            from,
            to,
            description: dto.description,
          },
        }),
      );
    }

    const type = direction === 'in' ? M.DEPOSIT : M.WITHDRAWAL;
    const place =
      direction === 'in' ? { to: dto.location } : { from: dto.location };

    if (dto.nature === 'LOAN') {
      if (!dto.lenderId)
        throw new BadRequestException(`A loan ${word} needs a lenderId`);
      const lenderId = dto.lenderId;
      return this.record(actor, async (tx) => {
        const lender = await tx.person.findUnique({ where: { id: lenderId } });
        if (!lender) throw new BadRequestException('lenderId does not exist');
        assertActivePerson(lender, 'lenderId');
        return {
          movement: {
            type,
            nature: MovementNature.LOAN,
            amount,
            date,
            ...place,
            personId: lenderId,
            description: dto.description,
          },
        };
      });
    }

    // CORRECTION: only for differences not tied to a recorded transaction (those are reversed instead).
    if (!dto.reason) {
      throw new BadRequestException(`A correction ${word} needs a reason`);
    }
    return this.record(actor, () =>
      Promise.resolve({
        movement: {
          type,
          nature: MovementNature.CORRECTION,
          amount,
          date,
          ...place,
          description: dto.reason,
        },
      }),
    );
  }

  /** Shared recording pipeline for every movement type. */
  private async record(
    actor: Actor,
    prepare: (
      tx: Prisma.TransactionClient,
      accounts: MovementAccounts,
    ) => Promise<Prepared>,
  ): Promise<MovementView> {
    try {
      return await this.prisma.$transaction(async (tx) => {
        const accounts = await loadMovementAccounts(tx);
        const { movement: m, allocations } = await prepare(tx, accounts);

        const lines = buildMovementLines(
          {
            type: m.type,
            nature: m.nature ?? null,
            amount: m.amount,
            from: m.from ?? null,
            to: m.to ?? null,
            personId: m.personId ?? null,
          },
          accounts,
        );
        await assertNoPnlLines(tx, lines);
        await this.guard.assertNoOverdraw(tx, lines);

        const created = await tx.paymentMovement.create({
          data: {
            type: m.type,
            nature: m.nature ?? null,
            amount: m.amount,
            date: parseDateOnly(m.date),
            fromAccountId: m.from ? accounts[m.from] : null,
            toAccountId: m.to ? accounts[m.to] : null,
            personId: m.personId ?? null,
            description: m.description ?? null,
            createdById: actor.user.id,
          },
        });
        if (allocations?.length) {
          await tx.reimbursementAllocation.createMany({
            data: allocations.map((a) => ({ ...a, movementId: created.id })),
          });
        }
        await this.ledger.postEntry(
          {
            entryDate: created.date,
            description: describe(m),
            sourceType: JournalSourceType.PAYMENT_MOVEMENT,
            sourceId: created.id,
            createdById: actor.user.id,
            lines,
          },
          tx,
        );

        const row = await tx.paymentMovement.findUniqueOrThrow({
          where: { id: created.id },
          include: movementInclude,
        });
        const view = toMovementView(row);
        await this.audit.record(
          {
            ...this.auditBase(actor, created.id),
            action: `treasury.${m.type.toLowerCase()}`,
            after: redact(view),
          },
          tx,
        );
        return view;
      });
    } catch (e) {
      if (
        isUniqueViolation(e, 'payment_movements_opening_balance_once', [
          'toAccountId',
        ])
      ) {
        throw new ConflictException(
          'This location already has an opening balance; reverse it first to enter a new one',
        );
      }
      throw e;
    }
  }

  private async assertMember(
    tx: Prisma.TransactionClient,
    personId: string,
  ): Promise<void> {
    const person = await tx.person.findUnique({ where: { id: personId } });
    if (!person) throw new BadRequestException('memberId does not exist');
    assertActivePerson(person, 'memberId');
    if (person.type !== PersonType.LC_MEMBER)
      throw new BadRequestException('memberId must be an LC member');
  }

  private resolveRange(query: HistoryQueryDto): DateRange {
    if (query.period && (query.dateFrom || query.dateTo)) {
      throw new BadRequestException(
        'Use either period or dateFrom/dateTo, not both',
      );
    }
    if (query.period) return periodRange(query.period, this.clock.now());
    if (!query.dateFrom && !query.dateTo)
      return periodRange('this_month', this.clock.now());
    const range = {
      from: query.dateFrom ?? '2000-01-01',
      to: query.dateTo ?? todayIn(this.clock.now()),
    };
    if (range.from > range.to)
      throw new BadRequestException('dateFrom must be on or before dateTo');
    return range;
  }

  private dateOr(date: string | undefined): string {
    return date ?? todayIn(this.clock.now());
  }

  private auditBase(actor: Actor, entityId: string) {
    return {
      actorUserId: actor.user.id,
      entityType: ENTITY,
      entityId,
      ipAddress: actor.ip,
    };
  }
}

function money(value: string): Prisma.Decimal {
  return new Prisma.Decimal(value);
}

/** Rows strictly after the cursor in (date desc, createdAt desc, id desc) order. */
function olderThan(key: CursorKey): Prisma.PaymentMovementWhereInput {
  const date = parseDateOnly(key.date);
  const createdAt = new Date(key.createdAt);
  return {
    OR: [
      { date: { lt: date } },
      { date, createdAt: { lt: createdAt } },
      { date, createdAt, id: { lt: key.id } },
    ],
  };
}

function describe(m: NewMovement): string {
  const where = (l?: TreasuryLocation) => (l ? LOCATION_LABELS[l] : '');
  const transfer = {
    CASH_DEPOSIT: `Cash deposit ${where(m.from)} → ${where(m.to)}`,
    CASH_WITHDRAWAL: `Cash withdrawal ${where(m.from)} → ${where(m.to)}`,
    BANK_TRANSFER: `Transfer ${where(m.from)} → ${where(m.to)}`,
  };
  const activity = movementActivity(m.type, m.from ?? null, m.to ?? null);
  const label: Record<M, string> = {
    TRANSFER:
      transfer[activity as keyof typeof transfer] ?? transfer.BANK_TRANSFER,
    DEPOSIT: `Deposit (${m.nature?.toLowerCase()}) to ${where(m.to)}`,
    WITHDRAWAL: `Withdrawal (${m.nature?.toLowerCase()}) from ${where(m.from)}`,
    MEMBER_HANDOVER: `Member handover to ${where(m.to)}`,
    MEMBER_REIMBURSEMENT: `Member reimbursement from ${where(m.from)}`,
    ADVANCE_TO_MEMBER: `Advance to member from ${where(m.from)}`,
    ADVANCE_RETURN: `Advance returned to ${where(m.to)}`,
    OPENING_BALANCE: `Opening balance ${where(m.to)}`,
    TERM_OPENING: `New term starting value ${where(m.to ?? m.from)}`,
  };
  return m.description ? `${label[m.type]}: ${m.description}` : label[m.type];
}
