import { OBJECT_STORAGE, type ObjectStorage } from '../storage/object-storage';
import {
  OnModuleInit,
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  ApprovalKind,
  ApprovalStatus,
  AccountClassification,
  JournalSourceType,
  PaymentSource,
  PersonType,
  Prisma,
  Role,
  TransactionStatus as Status,
  TransactionType,
} from '@prisma/client';
import {
  ApprovalActor,
  ApprovalsService,
  ApprovalView,
  needsApproval,
} from '../approvals/approvals.service';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import {
  isStale,
  lastChangeOf,
  StaleVersionException,
} from '../common/stale-version';
import { Clock } from '../common/clock';
import {
  DateRange,
  formatDateOnly,
  parseDateOnly,
  periodRange,
  todayIn,
} from '../common/dates';
import { LedgerService } from '../ledger/ledger.service';
import { TreasuryGuard } from '../treasury/treasury-guard';
import { PrismaService } from '../prisma/prisma.service';
import {
  CorrectTransactionDto,
  CreateTransactionDto,
  SettableStatus,
  UpdateTransactionDto,
} from './dto/transaction.dto';
import { ListTransactionsQueryDto } from './dto/list-transactions.dto';
import { buildJournalLines, loadPostingAccounts } from './posting';
import {
  toTransactionView,
  transactionInclude,
  TransactionRow,
  TransactionView,
} from './transaction.mapper';
import { checkTransactionRules, sourceFromMethod } from './transaction-rules';

const ENTITY = 'FinancialEvent';
const EDITABLE: Status[] = [Status.DRAFT, Status.PENDING];
const ZERO = new Prisma.Decimal(0);

/** The values a transaction will have after a create/update, before it is saved. */
interface TransactionState {
  type: TransactionType;
  amount: string;
  date: string;
  accountId: string;
  description: string | null;
  paymentSource: PaymentSource | null;
  counterpartyId: string | null;
  memberId: string | null;
}

export interface DailyTotal {
  date: string;
  income: string;
  expense: string;
  net: string;
}

export interface TransactionList {
  items: TransactionView[];
  page: number;
  pageSize: number;
  total: number;
  range: DateRange | null;
  dailyTotals: DailyTotal[];
  totals: Omit<DailyTotal, 'date'>;
  /** V12: Pending reminders of the same filter. Shown apart, never added to the totals. */
  pending: Omit<DailyTotal, 'date'>;
}

type Actor = ApprovalActor;

/** A write's result. [approval]: a Finance Manager's money action waits for VP Finance (V17). */
export type TransactionResult = TransactionView & { approval?: ApprovalView };

/**
 * The manual transaction book (spec §4).
 * Draft and Pending records never touch the ledger. Becoming DONE posts exactly one journal entry
 * in the same database transaction. A DONE record can't be edited, only reversed with a reason.
 */
@Injectable()
export class TransactionsService implements OnModuleInit {
  constructor(
    private readonly prisma: PrismaService,
    private readonly ledger: LedgerService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
    private readonly guard: TreasuryGuard,
    private readonly approvals: ApprovalsService,
    @Inject(OBJECT_STORAGE) private readonly storage: ObjectStorage,
  ) {}

  /** V17: what an approved Finance Manager request does, as the requester. */
  onModuleInit(): void {
    this.approvals.register(
      ApprovalKind.TRANSACTION_DONE,
      async (_, actor, req) => {
        await this.update(req.targetId!, { status: Status.DONE }, actor);
        return req.targetId;
      },
    );
    this.approvals.register(
      ApprovalKind.TRANSACTION_REVERSE,
      async (payload, actor, req) => {
        await this.reverse(
          req.targetId!,
          typeof payload.reason === 'string' ? payload.reason : '',
          actor,
        );
        return req.targetId;
      },
    );
  }

  /** "Mark Done: Expense 50.000 TND · Office" for the approvals list. */
  private summaryOf(verb: string, v: TransactionView): string {
    const type = v.type === TransactionType.INCOME ? 'Income' : 'Expense';
    const account = v.account.name.replace(/^LC \| /, '');
    return `${verb}: ${type} ${v.amount} TND · ${account}`;
  }

  // ───────────────────────── Commands ─────────────────────────

  async create(
    dto: CreateTransactionDto,
    actor: Actor,
  ): Promise<TransactionResult> {
    const responsibleUserId = await this.resolveResponsibleUser(
      dto.responsibleUserId,
      actor.user.id,
      actor,
      null,
    );
    const people = peopleFieldsFor(dto.type, dto);
    const payment = resolvePayment(dto.type, dto, people.memberId ?? null);
    const status: SettableStatus = dto.status ?? Status.DRAFT;
    // V17: a Finance Manager's "Done" is saved as a Draft and sent to VP Finance.
    const viaApproval = status === Status.DONE && needsApproval(actor);
    const saved: SettableStatus = viaApproval ? Status.DRAFT : status;
    const state: TransactionState = {
      type: dto.type,
      amount: dto.amount,
      date: dto.date ?? todayIn(this.clock.now()),
      accountId: dto.accountId,
      description: dto.description ?? null,
      paymentSource: payment.paymentSource ?? null,
      counterpartyId: people.counterpartyId ?? null,
      memberId: payment.memberId,
    };
    const classification = await this.validate(state, status === Status.DONE, [
      state.counterpartyId,
      state.memberId,
    ]);

    const view = await this.prisma.$transaction(async (tx) => {
      const created = await tx.financialEvent.create({
        data: {
          ...toDbFields(state),
          type: state.type,
          status: saved,
          responsibleUserId,
          createdById: actor.user.id,
        },
        include: transactionInclude,
      });
      const view = toTransactionView(created);
      await this.audit.record(
        {
          ...this.auditBase(actor, created.id),
          action: 'transaction.created',
          after: redact(view),
        },
        tx,
      );
      if (saved === Status.DONE)
        await this.post(created, classification, actor, tx);
      return view;
    });
    if (!viaApproval) return view;
    return { ...view, approval: await this.requestDone(view, actor) };
  }

  private requestDone(view: TransactionView, actor: Actor) {
    return this.approvals.request(
      {
        kind: ApprovalKind.TRANSACTION_DONE,
        targetId: view.id,
        payload: {},
        summary: this.summaryOf('Mark Done', view),
        amount: view.amount,
      },
      actor,
    );
  }

  /** [expectedVersion]: the `updatedAt` the edit was based on (V29 `If-Match`); refused if it moved on. */
  async update(
    id: string,
    dto: UpdateTransactionDto,
    actor: Actor,
    expectedVersion?: Date,
  ): Promise<TransactionResult> {
    const existing = await this.findRow(id);
    if (isStale(existing.updatedAt, expectedVersion)) {
      throw new StaleVersionException(
        'transaction',
        await lastChangeOf(this.prisma, ENTITY, id),
      );
    }
    if (!EDITABLE.includes(existing.status)) {
      throw new ConflictException(
        `${existing.status} transactions cannot be edited; reverse it instead`,
      );
    }

    const responsibleUserId = await this.resolveResponsibleUser(
      dto.responsibleUserId,
      existing.responsibleUserId,
      actor,
      existing.id,
    );
    const people = peopleFieldsFor(existing.type, dto);
    const payment = resolvePayment(
      existing.type,
      dto,
      people.memberId !== undefined ? people.memberId : existing.memberId,
    );
    const status = dto.status ?? (existing.status as SettableStatus);
    // V17: a Finance Manager's "Done" keeps the record as it is and is sent to VP Finance.
    const viaApproval = status === Status.DONE && needsApproval(actor);
    const saved = viaApproval ? (existing.status as SettableStatus) : status;
    const state: TransactionState = {
      type: existing.type,
      amount: dto.amount ?? existing.amount.toFixed(3),
      date: dto.date ?? formatDateOnly(existing.date),
      accountId: dto.accountId ?? existing.accountId,
      description:
        dto.description !== undefined ? dto.description : existing.description,
      paymentSource:
        payment.paymentSource !== undefined
          ? payment.paymentSource
          : existing.paymentSource,
      counterpartyId:
        people.counterpartyId !== undefined
          ? people.counterpartyId
          : existing.counterpartyId,
      memberId: payment.memberId,
    };
    // Only people newly set on this record must be active (old drafts stay editable).
    const classification = await this.validate(state, status === Status.DONE, [
      state.counterpartyId !== existing.counterpartyId
        ? state.counterpartyId
        : null,
      state.memberId !== existing.memberId ? state.memberId : null,
    ]);

    const after = await this.prisma.$transaction(async (tx) => {
      // Conditional update: if two requests race (e.g. both mark it Done), only one wins.
      const { count } = await tx.financialEvent.updateMany({
        where: {
          id,
          status: { in: EDITABLE },
          // V29: with If-Match, also lose the race to an edit saved since it was read.
          ...(expectedVersion ? { updatedAt: existing.updatedAt } : {}),
        },
        data: { ...toDbFields(state), status: saved, responsibleUserId },
      });
      if (count === 0) {
        if (expectedVersion) {
          throw new StaleVersionException(
            'transaction',
            await lastChangeOf(this.prisma, ENTITY, id),
          );
        }
        throw new ConflictException(
          'This transaction was changed by someone else; reload it',
        );
      }
      const updated = await tx.financialEvent.findUniqueOrThrow({
        where: { id },
        include: transactionInclude,
      });

      const before = toTransactionView(existing);
      const after = toTransactionView(updated);
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action:
            saved !== existing.status
              ? 'transaction.status_changed'
              : 'transaction.updated',
          before: redact(before),
          after: redact(after),
        },
        tx,
      );
      if (responsibleUserId !== existing.responsibleUserId) {
        await this.audit.record(
          {
            ...this.auditBase(actor, id),
            action: 'transaction.responsible_user_changed',
            before: { responsibleUserId: existing.responsibleUserId },
            after: { responsibleUserId },
          },
          tx,
        );
      }
      if (saved === Status.DONE)
        await this.post(updated, classification, actor, tx);
      return after;
    });
    if (!viaApproval) {
      // V33: VP Finance setting the status settles a manager's waiting request on it.
      if (saved !== existing.status) {
        await this.closeWaitingRequests(
          id,
          actor,
          saved === Status.DONE
            ? 'Marked Done directly by VP Finance'
            : 'The status was changed by VP Finance',
          saved === Status.DONE,
        );
      }
      return after;
    }
    return { ...after, approval: await this.requestDone(after, actor) };
  }

  /**
   * V33: delete a transaction.
   * - Draft / Pending (nothing posted): both finance roles.
   * - Done or reversed: VP Finance only, with a reason. A Done one is reversed first, so balances
   *   and the P&L are exactly as if it never existed; the journal keeps both entries (posted rows
   *   are never erased) and the audit log keeps a copy of the deleted record.
   * Refused while money depends on it (a reimbursement, a linked treasury movement, a correction).
   * Its waiting approval requests are cancelled and its receipts removed.
   */
  async delete(
    id: string,
    reason: string | undefined,
    actor: Actor,
  ): Promise<void> {
    const existing = await this.findRow(id);
    const posted =
      existing.status === Status.DONE || existing.status === Status.VOIDED;
    if (posted && actor.user.role !== Role.VP_FINANCE) {
      throw new ForbiddenException(
        'Only VP Finance can delete a Done or reversed transaction',
      );
    }
    const why = reason?.trim() ?? '';
    if (posted && why.length === 0) {
      throw new BadRequestException('Say why you delete it (a short reason)');
    }
    await assertNotReimbursed(this.prisma, id);
    const [linkedMovements, corrections] = await Promise.all([
      this.prisma.paymentMovement.count({ where: { linkedEventId: id } }),
      this.prisma.financialEvent.count({ where: { correctsEventId: id } }),
    ]);
    if (linkedMovements > 0 || corrections > 0 || existing.correctsEventId) {
      throw new ConflictException(
        'Other records depend on this transaction; reverse those first',
      );
    }

    // Done: take it out of the books first (a balanced reversal entry).
    if (existing.status === Status.DONE) {
      await this.reverse(id, `Deleted: ${why}`, actor);
    }

    const keys = await this.prisma.$transaction(async (tx) => {
      const row = await tx.financialEvent.findUniqueOrThrow({
        where: { id },
        include: transactionInclude,
      });
      await tx.approvalRequest.updateMany({
        where: { targetId: id, status: ApprovalStatus.PENDING },
        data: {
          status: ApprovalStatus.CANCELLED,
          decidedById: actor.user.id,
          decidedAt: this.clock.now(),
          note: 'The transaction was deleted',
        },
      });
      const files = await tx.attachment.findMany({
        where: { financialEventId: id },
        select: { storageKey: true },
      });
      await tx.attachment.deleteMany({ where: { financialEventId: id } });
      await this.audit.record(
        {
          ...this.auditBase(actor, id),
          action: 'transaction.deleted',
          before: redact(toTransactionView(row)),
          after: { deleted: true, reason: why || null },
        },
        tx,
      );
      await tx.financialEvent.delete({ where: { id } });
      return files.map((f) => f.storageKey);
    });
    // Receipt files: best effort after the commit (an orphan file is harmless, a lost record is not).
    for (const key of keys) {
      try {
        await this.storage.delete(key);
      } catch {
        // left in the bucket; the record is already gone
      }
    }
  }

  async reverse(
    id: string,
    reason: string,
    actor: Actor,
  ): Promise<TransactionResult> {
    const existing = await this.findRow(id);
    if (existing.status !== Status.DONE) {
      throw new ConflictException(
        `Only Done transactions can be reversed (this one is ${existing.status})`,
      );
    }
    if (needsApproval(actor)) {
      const view = toTransactionView(existing);
      const approval = await this.approvals.request(
        {
          kind: ApprovalKind.TRANSACTION_REVERSE,
          targetId: id,
          payload: { reason },
          summary: this.summaryOf('Reverse', view),
          amount: view.amount,
        },
        actor,
      );
      return { ...view, approval };
    }

    // Fast path: refuse early without opening a transaction (re-checked under the lock below).
    await assertNotReimbursed(this.prisma, id);

    const after = await this.prisma.$transaction((tx) =>
      this.reverseInTx(tx, existing, reason, actor),
    );
    await this.closeWaitingRequests(id, actor, 'The transaction was reversed');
    return after;
  }

  /** The reversal itself, inside the caller's database transaction (also used by [correct]). */
  private async reverseInTx(
    tx: Prisma.TransactionClient,
    existing: TransactionRow,
    reason: string,
    actor: Actor,
  ): Promise<TransactionView> {
    const id = existing.id;
    if (
      existing.paymentSource === PaymentSource.PERSONAL_FUNDS &&
      existing.memberId
    ) {
      // Same lock as TreasuryService.reimbursement(): a reimbursement of this member's
      // expenses and this reversal can't interleave, so the check below can't go stale.
      const owed = await tx.chartOfAccount.findUniqueOrThrow({
        where: { systemKey: 'OWED_TO_MEMBERS' },
        select: { id: true },
      });
      await this.guard.lock(
        tx,
        TreasuryGuard.memberKey(owed.id, existing.memberId),
      );
      await assertNotReimbursed(tx, id);
    }

    const { count } = await tx.financialEvent.updateMany({
      where: { id, status: Status.DONE },
      data: { status: Status.VOIDED },
    });
    if (count === 0)
      throw new ConflictException('This transaction was already reversed');

    const entry = await tx.journalEntry.findFirstOrThrow({
      where: {
        sourceType: JournalSourceType.FINANCIAL_EVENT,
        sourceId: id,
        reversesEntryId: null,
      },
      include: { lines: true },
    });
    // Reversing income that was already spent would overdraw the location: same guard.
    await this.guard.assertNoOverdraw(
      tx,
      entry.lines.map((l) => ({
        accountId: l.accountId,
        personId: l.personId,
        debit: l.credit,
        credit: l.debit,
      })),
    );
    await this.ledger.reverseEntry(entry.id, reason, actor.user.id, tx);

    const updated = await tx.financialEvent.findUniqueOrThrow({
      where: { id },
      include: transactionInclude,
    });
    const after = toTransactionView(updated);
    await this.audit.record(
      {
        ...this.auditBase(actor, id),
        action: 'transaction.reversed',
        before: redact(toTransactionView(existing)),
        after: redact({ ...after, reason }),
      },
      tx,
    );
    return after;
  }

  /**
   * V33: VP Finance acting directly settles a manager's waiting requests on that record: marking it
   * Done answers a "Mark Done" request (approved by them); reversing, deleting or another status
   * cancels them. Not when the change *is* an approved request being applied.
   */
  private async closeWaitingRequests(
    id: string,
    actor: Actor,
    note: string,
    approvedDone = false,
  ): Promise<void> {
    if (actor.user.role !== Role.VP_FINANCE || actor.approvedById) return;
    const now = this.clock.now();
    if (approvedDone) {
      await this.prisma.approvalRequest.updateMany({
        where: {
          targetId: id,
          status: ApprovalStatus.PENDING,
          kind: ApprovalKind.TRANSACTION_DONE,
        },
        data: {
          status: ApprovalStatus.APPROVED,
          decidedById: actor.user.id,
          decidedAt: now,
          note,
          resultId: id,
        },
      });
    }
    await this.prisma.approvalRequest.updateMany({
      where: { targetId: id, status: ApprovalStatus.PENDING },
      data: {
        status: ApprovalStatus.CANCELLED,
        decidedById: actor.user.id,
        decidedAt: now,
        note,
      },
    });
  }

  /**
   * V33: VP Finance changes a Done transaction the accounting way: in one database transaction the
   * old one is reversed (with the reason) and the corrected one is posted, linked to it
   * (`correctsEventId`). Balances and the P&L show only the corrected figures; the journal and
   * audit log keep both.
   */
  async correct(
    id: string,
    dto: CorrectTransactionDto,
    actor: Actor,
  ): Promise<TransactionResult> {
    if (actor.user.role !== Role.VP_FINANCE) {
      throw new ForbiddenException(
        'Only VP Finance can correct a Done transaction',
      );
    }
    const existing = await this.findRow(id);
    if (existing.status !== Status.DONE) {
      throw new ConflictException(
        `Only Done transactions can be corrected (this one is ${existing.status}); edit it instead`,
      );
    }
    const reason = dto.reason.trim();
    if (!reason) throw new BadRequestException('Say why you correct it');
    await assertNotReimbursed(this.prisma, id);
    const linked = await this.prisma.paymentMovement.count({
      where: { linkedEventId: id },
    });
    if (linked > 0) {
      throw new ConflictException(
        'A treasury movement depends on this transaction; reverse it first',
      );
    }

    // The corrected record, checked before anything changes.
    const responsibleUserId = await this.resolveResponsibleUser(
      dto.responsibleUserId,
      existing.responsibleUserId,
      actor,
      id,
    );
    const people = peopleFieldsFor(existing.type, dto);
    const payment = resolvePayment(existing.type, dto, people.memberId ?? null);
    const state: TransactionState = {
      type: existing.type,
      amount: dto.amount,
      date: dto.date ?? formatDateOnly(existing.date),
      accountId: dto.accountId,
      description: dto.description ?? null,
      paymentSource: payment.paymentSource ?? null,
      counterpartyId: people.counterpartyId ?? null,
      memberId: payment.memberId,
    };
    const classification = await this.validate(state, true, [
      state.counterpartyId !== existing.counterpartyId
        ? state.counterpartyId
        : null,
      state.memberId !== existing.memberId ? state.memberId : null,
    ]);

    const view = await this.prisma.$transaction(async (tx) => {
      await this.reverseInTx(tx, existing, `Corrected: ${reason}`, actor);
      const created = await tx.financialEvent.create({
        data: {
          ...toDbFields(state),
          type: state.type,
          status: Status.DONE,
          responsibleUserId,
          createdById: actor.user.id,
          correctsEventId: id,
        },
        include: transactionInclude,
      });
      const view = toTransactionView(created);
      await this.audit.record(
        {
          ...this.auditBase(actor, created.id),
          action: 'transaction.corrected',
          before: redact(toTransactionView(existing)),
          after: redact({ ...view, reason, correctsEventId: id }),
        },
        tx,
      );
      await this.post(created, classification, actor, tx);
      return view;
    });
    await this.closeWaitingRequests(id, actor, 'The transaction was corrected');
    return view;
  }

  // ───────────────────────── Queries ─────────────────────────

  async get(id: string) {
    const row = await this.findRow(id);
    const [journalEntries, auditHistory] = await Promise.all([
      this.prisma.journalEntry.findMany({
        where: { sourceType: JournalSourceType.FINANCIAL_EVENT, sourceId: id },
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
      ...toTransactionView(row),
      // V17: what is waiting for VP Finance on this record.
      pendingApprovals: await this.approvals.pendingFor(id),
      journalEntries: journalEntries.map((e) => ({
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
        before: a.before,
        after: a.after,
      })),
    };
  }

  async list(query: ListTransactionsQueryDto): Promise<TransactionList> {
    const range = this.resolveRange(query);
    const where = buildWhere(query, range);

    const [total, rows, totals, pending] = await Promise.all([
      this.prisma.financialEvent.count({ where }),
      this.prisma.financialEvent.findMany({
        where,
        include: transactionInclude,
        orderBy: [{ [query.sort]: query.order }, { createdAt: query.order }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.dailyTotals(
        where,
        query.includeExchange ? this.exchangeWhere(range, query.q) : null,
      ),
      this.statusTotals(where, Status.PENDING),
    ]);

    return {
      items: rows.map(toTransactionView),
      page: query.page,
      pageSize: query.pageSize,
      total,
      range,
      ...totals,
      pending,
    };
  }

  // ───────────────────────── Helpers ─────────────────────────

  /**
   * Spec §2: the responsible user defaults to the logged-in user and only VP Finance may change it.
   * A refused attempt is audited (outside any transaction, so the record survives the 403).
   */
  private async resolveResponsibleUser(
    requested: string | undefined,
    current: string,
    actor: Actor,
    eventId: string | null,
  ): Promise<string> {
    if (requested === undefined || requested === current) return current;

    if (actor.user.role !== Role.VP_FINANCE) {
      await this.audit.record({
        ...this.auditBase(actor, eventId),
        action: 'transaction.responsible_user_change_denied',
        before: { responsibleUserId: current },
        after: { attemptedResponsibleUserId: requested },
      });
      throw new ForbiddenException(
        'Only VP Finance can change the responsible user',
      );
    }

    const target = await this.prisma.user.findUnique({
      where: { id: requested },
    });
    if (!target || !target.isActive) {
      throw new BadRequestException(
        'The responsible user must be an active user',
      );
    }
    return requested;
  }

  /** Checks account, people and the §4 rules. Returns the account's classification. */
  private async validate(
    state: TransactionState,
    done: boolean,
    newlyReferenced: (string | null)[] = [],
  ): Promise<AccountClassification> {
    const account = await this.prisma.chartOfAccount.findUnique({
      where: { id: state.accountId },
    });
    if (!account || !account.isPostable || !account.isActive) {
      throw new BadRequestException(
        'accountId must be an active, postable Chart of Accounts entry',
      );
    }

    const problems = checkTransactionRules({
      type: state.type,
      classification: account.classification,
      paymentSource: state.paymentSource,
      counterpartyId: state.counterpartyId,
      memberId: state.memberId,
      done,
    });

    const ids = [state.counterpartyId, state.memberId].filter(
      (x): x is string => !!x,
    );
    const persons = await this.prisma.person.findMany({
      where: { id: { in: ids } },
    });
    const byId = new Map(persons.map((p) => [p.id, p]));
    if (state.counterpartyId && !byId.has(state.counterpartyId)) {
      problems.push(
        `${state.type === TransactionType.INCOME ? 'payerId' : 'payeeId'} does not exist`,
      );
    }
    if (state.memberId) {
      const member = byId.get(state.memberId);
      const field =
        state.type === TransactionType.INCOME
          ? 'receivedByMemberId'
          : 'paidByMemberId';
      if (!member) problems.push(`${field} does not exist`);
      else if (member.type !== PersonType.LC_MEMBER)
        problems.push(`${field} must be an LC member`);
    }

    for (const id of newlyReferenced) {
      const p = id ? byId.get(id) : undefined;
      if (p && !p.isActive)
        problems.push(
          `${p.fullName} is inactive and cannot be used in new records`,
        );
    }

    if (problems.length > 0)
      throw new BadRequestException({ message: problems });
    return account.classification;
  }

  private async post(
    row: TransactionRow,
    classification: AccountClassification,
    actor: Actor,
    tx: Prisma.TransactionClient,
  ): Promise<void> {
    const accounts = await loadPostingAccounts(tx);
    const lines = buildJournalLines(
      {
        type: row.type,
        amount: row.amount,
        accountId: row.accountId,
        classification,
        // validate(…, done=true) guarantees these are present.
        paymentSource: row.paymentSource as PaymentSource,
        memberId: row.memberId,
      },
      accounts,
    );
    // Same rule as treasury operations: never overdraw Bank 1 / Bank 2 / Petty Cash,
    // never spend more than a member holds or was advanced. Throws 400 → whole tx rolls back.
    await this.guard.assertNoOverdraw(tx, lines);
    await this.ledger.postEntry(
      {
        entryDate: row.date,
        description: `${row.type === TransactionType.INCOME ? 'Income' : 'Expense'}: ${row.description ?? row.account.name}`,
        sourceType: JournalSourceType.FINANCIAL_EVENT,
        sourceId: row.id,
        createdById: actor.user.id,
        lines,
      },
      tx,
    );
  }

  /** Exchange payments in the list's range (and matching the search by participant name). */
  private exchangeWhere(
    range: DateRange | null,
    q: string | undefined,
  ): Prisma.ExchangePaymentWhereInput {
    const search = q?.trim();
    return {
      reversedAt: null,
      date: range
        ? { gte: parseDateOnly(range.from), lte: parseDateOnly(range.to) }
        : undefined,
      collection: search
        ? {
            participant: {
              fullName: { contains: search, mode: 'insensitive' },
            },
          }
        : undefined,
    };
  }

  /** Income / expense / net of the records with [status] (refunds as negative income). Never posted. */
  private async statusTotals(
    where: Prisma.FinancialEventWhereInput,
    status: Status,
  ): Promise<Omit<DailyTotal, 'date'>> {
    const [groups, contra] = await Promise.all([
      this.prisma.financialEvent.groupBy({
        by: ['type', 'accountId'],
        where: { AND: [where, { status }] },
        _sum: { amount: true },
      }),
      this.prisma.chartOfAccount.findMany({
        where: { classification: AccountClassification.CONTRA_REVENUE },
        select: { id: true },
      }),
    ]);
    const contraIds = new Set(contra.map((a) => a.id));
    let income = ZERO;
    let expense = ZERO;
    for (const g of groups) {
      const amount = g._sum.amount ?? ZERO;
      if (g.type === TransactionType.EXPENSE) expense = expense.plus(amount);
      else if (contraIds.has(g.accountId)) income = income.minus(amount);
      else income = income.plus(amount);
    }
    return money(income, expense);
  }

  /**
   * Income/expense/net per day, counting only DONE records (actual money), refunds as negative income.
   * With [exchange] (V12), non-reversed exchange payments are added as income on their date: they are
   * real money received (counted once in the P&L through their own journal entry).
   */
  private async dailyTotals(
    where: Prisma.FinancialEventWhereInput,
    exchange: Prisma.ExchangePaymentWhereInput | null = null,
  ): Promise<Pick<TransactionList, 'dailyTotals' | 'totals'>> {
    const [groups, contra, exchangeGroups] = await Promise.all([
      this.prisma.financialEvent.groupBy({
        by: ['date', 'type', 'accountId'],
        where: { AND: [where, { status: Status.DONE }] },
        _sum: { amount: true },
        orderBy: { date: 'asc' },
      }),
      this.prisma.chartOfAccount.findMany({
        where: { classification: AccountClassification.CONTRA_REVENUE },
        select: { id: true },
      }),
      exchange
        ? this.prisma.exchangePayment.groupBy({
            by: ['date'],
            where: exchange,
            _sum: { amount: true },
          })
        : Promise.resolve([]),
    ]);
    const contraIds = new Set(contra.map((a) => a.id));

    const days = new Map<
      string,
      { income: Prisma.Decimal; expense: Prisma.Decimal }
    >();
    for (const g of groups) {
      const day = formatDateOnly(g.date);
      const t = days.get(day) ?? { income: ZERO, expense: ZERO };
      const amount = g._sum.amount ?? ZERO;
      if (g.type === TransactionType.EXPENSE)
        t.expense = t.expense.plus(amount);
      else if (contraIds.has(g.accountId)) t.income = t.income.minus(amount);
      else t.income = t.income.plus(amount);
      days.set(day, t);
    }
    for (const g of exchangeGroups) {
      const day = formatDateOnly(g.date);
      const t = days.get(day) ?? { income: ZERO, expense: ZERO };
      t.income = t.income.plus(g._sum.amount ?? ZERO);
      days.set(day, t);
    }

    let income = ZERO;
    let expense = ZERO;
    const dailyTotals = [...days.entries()]
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([date, t]) => {
        income = income.plus(t.income);
        expense = expense.plus(t.expense);
        return { date, ...money(t.income, t.expense) };
      });
    return { dailyTotals, totals: money(income, expense) };
  }

  private resolveRange(query: ListTransactionsQueryDto): DateRange | null {
    if (query.period && (query.dateFrom || query.dateTo)) {
      throw new BadRequestException(
        'Use either period or dateFrom/dateTo, not both',
      );
    }
    if (query.period) return periodRange(query.period, this.clock.now());
    if (!query.dateFrom && !query.dateTo) return null;
    const range = {
      from: query.dateFrom ?? '0001-01-01',
      to: query.dateTo ?? '9999-12-31',
    };
    if (range.from > range.to)
      throw new BadRequestException('dateFrom must be on or before dateTo');
    return range;
  }

  private async findRow(id: string): Promise<TransactionRow> {
    const row = await this.prisma.financialEvent.findUnique({
      where: { id },
      include: transactionInclude,
    });
    if (!row) throw new NotFoundException('Transaction not found');
    return row;
  }

  private auditBase(actor: Actor, entityId: string | null) {
    return {
      actorUserId: actor.user.id,
      entityType: ENTITY,
      entityId,
      ipAddress: actor.ip,
    };
  }
}

// ───────────────────────── Pure helpers ─────────────────────────

/**
 * Maps the spec's people fields to the generic columns, rejecting the other type's fields.
 * `undefined` = not sent (keep current value), `null` = clear it.
 */
function peopleFieldsFor(
  type: TransactionType,
  dto: Pick<
    CreateTransactionDto,
    'payerId' | 'receivedByMemberId' | 'payeeId' | 'paidByMemberId'
  >,
): { counterpartyId?: string | null; memberId?: string | null } {
  if (type === TransactionType.INCOME) {
    if (dto.payeeId !== undefined || dto.paidByMemberId !== undefined) {
      throw new BadRequestException({
        message: [
          'An income has no payee/paidBy fields: use payerId and receivedByMemberId',
        ],
      });
    }
    return { counterpartyId: dto.payerId, memberId: dto.receivedByMemberId };
  }
  if (dto.payerId !== undefined || dto.receivedByMemberId !== undefined) {
    throw new BadRequestException({
      message: [
        'An expense has no payer/receivedBy fields: use payeeId and paidByMemberId',
      ],
    });
  }
  return { counterpartyId: dto.payeeId, memberId: dto.paidByMemberId };
}

/**
 * Works out the payment source and member to store.
 * - paymentMethod sent: the source is derived with sourceFromMethod (VP decision V1). A bank
 *   clears a member kept from before; a member sent together with a bank is rejected.
 * - otherwise: paymentSource as sent (or undefined = keep), the legacy path for old records.
 * `memberId` is the effective member (sent, else existing). Returned `paymentSource`
 * undefined = keep the current value.
 */
export function resolvePayment(
  type: TransactionType,
  dto: Pick<
    CreateTransactionDto,
    'paymentSource' | 'paymentMethod' | 'receivedByMemberId' | 'paidByMemberId'
  >,
  memberId: string | null,
): { paymentSource?: PaymentSource | null; memberId: string | null } {
  if (dto.paymentMethod === undefined)
    return { paymentSource: dto.paymentSource, memberId };
  if (dto.paymentSource !== undefined) {
    throw new BadRequestException({
      message: ['Send either paymentMethod or paymentSource, not both'],
    });
  }
  const memberSent =
    (type === TransactionType.INCOME
      ? dto.receivedByMemberId
      : dto.paidByMemberId) ?? null;
  const isBank =
    dto.paymentMethod === 'BANK_1' || dto.paymentMethod === 'BANK_2';
  if (isBank && memberSent) {
    throw new BadRequestException({
      message: ['A bank payment has no member: leave the member empty'],
    });
  }
  const effectiveMember = isBank ? null : memberId;
  return {
    paymentSource: sourceFromMethod(type, dto.paymentMethod, effectiveMember),
    memberId: effectiveMember,
  };
}

/** A reimbursed expense can't disappear: the member would silently end up owing the LC. */
async function assertNotReimbursed(
  db: Prisma.TransactionClient,
  financialEventId: string,
): Promise<void> {
  const active = await db.reimbursementAllocation.count({
    where: { financialEventId, movement: { reversedAt: null } },
  });
  if (active > 0) {
    throw new ConflictException(
      'This expense has been reimbursed; reverse the reimbursement first',
    );
  }
}

function toDbFields(state: TransactionState) {
  return {
    amount: new Prisma.Decimal(state.amount),
    date: parseDateOnly(state.date),
    accountId: state.accountId,
    description: state.description,
    paymentSource: state.paymentSource,
    counterpartyId: state.counterpartyId,
    memberId: state.memberId,
  };
}

function buildWhere(
  query: ListTransactionsQueryDto,
  range: DateRange | null,
): Prisma.FinancialEventWhereInput {
  const and: Prisma.FinancialEventWhereInput[] = [];
  if (range)
    and.push({
      date: { gte: parseDateOnly(range.from), lte: parseDateOnly(range.to) },
    });
  if (query.type) and.push({ type: query.type });
  if (query.accountId) and.push({ accountId: query.accountId });
  if (query.responsibleUserId)
    and.push({ responsibleUserId: query.responsibleUserId });
  if (query.status?.length) and.push({ status: { in: query.status } });
  if (query.paymentSource) and.push({ paymentSource: query.paymentSource });
  if (query.personId) {
    and.push({
      OR: [{ counterpartyId: query.personId }, { memberId: query.personId }],
    });
  }
  if (query.hasProof !== undefined) {
    and.push({ attachments: query.hasProof ? { some: {} } : { none: {} } });
  }
  const q = query.q?.trim();
  if (q) {
    const contains = { contains: q, mode: 'insensitive' as const };
    and.push({
      OR: [
        { description: contains },
        { counterparty: { fullName: contains } },
        { member: { fullName: contains } },
      ],
    });
  }
  return { AND: and };
}

function money(income: Prisma.Decimal, expense: Prisma.Decimal) {
  return {
    income: income.toFixed(3),
    expense: expense.toFixed(3),
    net: income.minus(expense).toFixed(3),
  };
}
