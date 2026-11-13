import { BadRequestException, Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import type { AuthUser } from '../auth/auth.types';
import { Clock } from '../common/clock';
import { formatDateOnly, parseDateOnly } from '../common/dates';
import { collectionAmounts } from '../exchange/payment-status';
import { PrismaService } from '../prisma/prisma.service';
import { PnlService } from '../reports/pnl.service';
import { EXPORT_SECTIONS, ExportQueryDto, ExportSection } from './export.dto';
import { label } from './labels';
import { buildWorkbook, SheetSpec } from './workbook';

const ZERO = new Prisma.Decimal(0);
const day = (d: Date | null | undefined) => (d ? formatDateOnly(d) : '');
const money = (d: Prisma.Decimal | null | undefined) =>
  d == null ? null : d.toFixed(3);
/** Tunis wall time, for "created at" columns. */
const when = (d: Date | null | undefined) =>
  d
    ? d.toLocaleString('en-GB', { timeZone: 'Africa/Tunis', hour12: false })
    : '';

/** Longest period one file may cover (keeps the file small enough to mail). */
const MAX_DAYS = 3 * 366;

/**
 * Data export (spec §14.2 reports; VP request 2026-11-13): one Excel file, one sheet per
 * section, for a period and optional filters. Read-only: it changes nothing, but every
 * export is written to the audit log (who exported what) because it carries personal data.
 */
@Injectable()
export class ExportService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly pnl: PnlService,
    private readonly audit: AuditService,
    private readonly clock: Clock,
  ) {}

  async workbook(q: ExportQueryDto, user: AuthUser, ip: string | null) {
    if (q.dateFrom > q.dateTo)
      throw new BadRequestException('dateFrom must be on or before dateTo');
    const days =
      (parseDateOnly(q.dateTo).getTime() -
        parseDateOnly(q.dateFrom).getTime()) /
      86_400_000;
    if (days > MAX_DAYS)
      throw new BadRequestException('A file can cover at most 3 years');

    const wanted = new Set<ExportSection>(
      q.sections?.length ? q.sections : EXPORT_SECTIONS,
    );
    const range = {
      gte: parseDateOnly(q.dateFrom),
      lte: parseDateOnly(q.dateTo),
    };
    const sheets: SheetSpec[] = [];
    const counts: [string, number][] = [];
    const add = (s: SheetSpec) => {
      sheets.push(s);
      counts.push([s.name, s.rows.length]);
    };

    if (wanted.has('transactions')) add(await this.transactions(q, range));
    if (wanted.has('journal')) add(await this.journal(q, range));
    if (wanted.has('pnl')) add(await this.pnlSheet(q));
    if (wanted.has('treasury')) add(await this.treasury(q, range));
    if (wanted.has('people')) add(await this.people(q));
    if (wanted.has('exchange')) {
      add(await this.exchange(q));
      add(await this.exchangePayments(q, range));
    }
    if (wanted.has('dm')) {
      const [months, payments] = await this.dm(q);
      add(months);
      add(payments);
    }
    if (wanted.has('todos')) add(await this.todos(q, range));
    if (wanted.has('accounts')) add(await this.accounts());
    if (wanted.has('summary'))
      sheets.unshift(await this.summary(q, user, counts));

    const now = this.clock.now();
    const wb = buildWorkbook(sheets, { creator: 'Lucky7', created: now });
    const buffer = Buffer.from(await wb.xlsx.writeBuffer());
    await this.audit.record({
      actorUserId: user.id,
      ipAddress: ip,
      action: 'data.exported',
      entityType: 'Export',
      entityId: user.id,
      after: {
        dateFrom: q.dateFrom,
        dateTo: q.dateTo,
        sections: [...wanted],
        filters: this.filters(q),
      },
    });
    return {
      buffer,
      fileName: `Lucky7-export-${q.dateFrom}-to-${q.dateTo}.xlsx`,
    };
  }

  private filters(q: ExportQueryDto) {
    return Object.fromEntries(
      (
        [
          'type',
          'status',
          'accountId',
          'personId',
          'location',
          'direction',
        ] as const
      )
        .filter((k) => q[k])
        .map((k) => [k, q[k]]),
    );
  }

  // ── Summary ──
  private async summary(
    q: ExportQueryDto,
    user: AuthUser,
    counts: [string, number][],
  ): Promise<SheetSpec> {
    const r = await this.pnl.report({
      period: 'custom',
      dateFrom: q.dateFrom,
      dateTo: q.dateTo,
    });
    const names = await this.names(q);
    const rows = [
      { item: 'Period', value: `${q.dateFrom} to ${q.dateTo}` },
      { item: 'Exported by', value: user.fullName ?? user.email },
      { item: 'Exported on', value: when(this.clock.now()) },
      { item: 'Filters', value: names || 'None: everything' },
      { item: '', value: '' },
      { item: 'Revenue', amount: r.revenue.total },
      { item: 'Refunds and discounts', amount: r.contraRevenue.total },
      { item: 'Net revenue', amount: r.netRevenue },
      { item: 'Total expenses', amount: r.totalExpenses },
      {
        item: `Result (${label(r.result) || r.result.toLowerCase()})`,
        amount: r.net,
      },
      { item: '', value: '' },
      { item: `Bank 1 on ${r.cash.asOf}`, amount: r.cash.locations.BANK_1 },
      { item: `Bank 2 on ${r.cash.asOf}`, amount: r.cash.locations.BANK_2 },
      {
        item: `Petty Cash on ${r.cash.asOf}`,
        amount: r.cash.locations.PETTY_CASH,
      },
      { item: `Total bank and cash on ${r.cash.asOf}`, amount: r.cash.total },
      { item: '', value: '' },
      ...counts.map(([sheet, n]) => ({
        item: `Rows in "${sheet}"`,
        value: String(n),
      })),
    ];
    return {
      name: 'Summary',
      intro: ['Lucky7 data export', `Period: ${q.dateFrom} to ${q.dateTo}`],
      columns: [
        { key: 'item', header: 'Item', width: 38 },
        { key: 'value', header: 'Value', width: 40 },
        { key: 'amount', header: 'Amount (TND)', width: 18, money: true },
      ],
      rows,
    };
  }

  /** The filters in words, for the summary. */
  private async names(q: ExportQueryDto) {
    const parts: string[] = [];
    if (q.type) parts.push(`Type: ${label(q.type)}`);
    if (q.status) parts.push(`Status: ${label(q.status)}`);
    if (q.location) parts.push(`Place: ${label(q.location)}`);
    if (q.direction) parts.push(`Exchange: ${label(q.direction)}`);
    if (q.accountId) {
      const a = await this.prisma.chartOfAccount.findUnique({
        where: { id: q.accountId },
      });
      parts.push(`Account: ${a?.name ?? q.accountId}`);
    }
    if (q.personId) {
      const p = await this.prisma.person.findUnique({
        where: { id: q.personId },
      });
      parts.push(`Person: ${p?.fullName ?? q.personId}`);
    }
    return parts.join(' · ');
  }

  // ── Transactions ──
  private async transactions(
    q: ExportQueryDto,
    range: { gte: Date; lte: Date },
  ): Promise<SheetSpec> {
    const rows = await this.prisma.financialEvent.findMany({
      where: {
        date: range,
        type: q.type,
        status: q.status,
        accountId: q.accountId,
        paymentSource: q.location,
        OR: q.personId
          ? [{ counterpartyId: q.personId }, { memberId: q.personId }]
          : undefined,
      },
      include: {
        account: { select: { name: true, classification: true } },
        counterparty: { select: { fullName: true } },
        member: { select: { fullName: true } },
        responsibleUser: { select: { fullName: true } },
        createdBy: { select: { fullName: true } },
        _count: { select: { attachments: true } },
      },
      orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
    });
    return {
      name: 'Transactions',
      columns: [
        { key: 'date', header: 'Date', width: 12 },
        { key: 'type', header: 'Type', width: 10 },
        { key: 'status', header: 'Status', width: 11 },
        { key: 'income', header: 'Income (TND)', width: 15, money: true },
        { key: 'expense', header: 'Expense (TND)', width: 15, money: true },
        { key: 'account', header: 'Account', width: 48 },
        { key: 'section', header: 'P&L section', width: 20 },
        { key: 'paidWith', header: 'Paid with / received in', width: 22 },
        { key: 'counterparty', header: 'Payer / payee', width: 24 },
        { key: 'member', header: 'Member', width: 22 },
        { key: 'description', header: 'Description', width: 40 },
        { key: 'responsible', header: 'Responsible', width: 20 },
        { key: 'createdBy', header: 'Created by', width: 20 },
        { key: 'createdAt', header: 'Created at', width: 20 },
        { key: 'proof', header: 'Receipts', width: 10 },
        { key: 'id', header: 'Reference', width: 38 },
      ],
      rows: rows.map((t) => ({
        date: day(t.date),
        type: label(t.type),
        status: label(t.status),
        income: t.type === 'INCOME' ? money(t.amount) : null,
        expense: t.type === 'EXPENSE' ? money(t.amount) : null,
        account: t.account.name,
        section: label(t.account.classification),
        paidWith: label(t.paymentSource),
        counterparty: t.counterparty?.fullName ?? '',
        member: t.member?.fullName ?? '',
        description: t.description ?? '',
        responsible: t.responsibleUser.fullName,
        createdBy: t.createdBy.fullName,
        createdAt: when(t.createdAt),
        proof: t._count.attachments,
        id: t.id,
      })),
    };
  }

  // ── Journal: every posted line (the accountant's view) ──
  private async journal(
    q: ExportQueryDto,
    range: { gte: Date; lte: Date },
  ): Promise<SheetSpec> {
    const lines = await this.prisma.journalLine.findMany({
      where: {
        entry: { entryDate: range },
        accountId: q.accountId,
        personId: q.personId,
        account: q.location ? { systemKey: q.location } : undefined,
      },
      include: {
        entry: true,
        account: { select: { name: true, classification: true } },
        person: { select: { fullName: true } },
      },
      orderBy: [
        { entry: { entryDate: 'asc' } },
        { entry: { createdAt: 'asc' } },
      ],
    });
    return {
      name: 'Journal',
      columns: [
        { key: 'date', header: 'Date', width: 12 },
        { key: 'description', header: 'Description', width: 44 },
        { key: 'source', header: 'From', width: 20 },
        { key: 'account', header: 'Account', width: 48 },
        { key: 'section', header: 'Section', width: 20 },
        { key: 'debit', header: 'Debit (TND)', width: 15, money: true },
        { key: 'credit', header: 'Credit (TND)', width: 15, money: true },
        { key: 'person', header: 'Person', width: 22 },
        { key: 'reversal', header: 'Reversal', width: 10 },
        { key: 'reason', header: 'Reversal reason', width: 30 },
        { key: 'entry', header: 'Entry reference', width: 38 },
      ],
      rows: lines.map((l) => ({
        date: day(l.entry.entryDate),
        description: l.entry.description,
        source: label(l.entry.sourceType),
        account: l.account.name,
        section: label(l.account.classification),
        debit: l.debit.isZero() ? null : money(l.debit),
        credit: l.credit.isZero() ? null : money(l.credit),
        person: l.person?.fullName ?? '',
        reversal: l.entry.reversesEntryId ? 'Yes' : '',
        reason: l.entry.reversalReason ?? '',
        entry: l.entry.id,
      })),
    };
  }

  // ── P&L ──
  private async pnlSheet(q: ExportQueryDto): Promise<SheetSpec> {
    const r = await this.pnl.report({
      period: 'custom',
      dateFrom: q.dateFrom,
      dateTo: q.dateTo,
    });
    const rows: Record<string, string | null>[] = [];
    const section = (
      name: string,
      s: {
        total: string;
        groups: {
          name: string;
          total: string;
          accounts: { name: string; amount: string }[];
        }[];
      },
    ) => {
      for (const g of s.groups)
        for (const a of g.accounts)
          rows.push({
            section: name,
            group: g.name,
            account: a.name,
            amount: a.amount,
          });
      rows.push({
        section: name,
        group: '',
        account: `Total ${name.toLowerCase()}`,
        amount: s.total,
      });
    };
    section('Revenue', r.revenue);
    section('Refunds and discounts', r.contraRevenue);
    rows.push({
      section: '',
      group: '',
      account: 'Net revenue',
      amount: r.netRevenue,
    });
    for (const c of Object.values(r.costs)) section(c.label, c);
    rows.push({
      section: '',
      group: '',
      account: 'Total of all expenses',
      amount: r.totalExpenses,
    });
    rows.push({
      section: '',
      group: '',
      account: `Result: ${label(r.result) || r.result.toLowerCase()}`,
      amount: r.net,
    });
    return {
      name: 'P&L',
      intro: ['Profit and loss', `${r.range.from} to ${r.range.to}`],
      columns: [
        { key: 'section', header: 'Section', width: 24 },
        { key: 'group', header: 'Group', width: 36 },
        { key: 'account', header: 'Account', width: 52 },
        { key: 'amount', header: 'Amount (TND)', width: 16, money: true },
      ],
      rows,
    };
  }

  // ── Treasury operations ──
  private async treasury(
    q: ExportQueryDto,
    range: { gte: Date; lte: Date },
  ): Promise<SheetSpec> {
    const rows = await this.prisma.paymentMovement.findMany({
      where: {
        date: range,
        personId: q.personId,
        OR: q.location
          ? [
              { fromAccount: { systemKey: q.location } },
              { toAccount: { systemKey: q.location } },
            ]
          : undefined,
      },
      include: {
        fromAccount: { select: { name: true } },
        toAccount: { select: { name: true } },
        person: { select: { fullName: true } },
        createdBy: { select: { fullName: true } },
      },
      orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
    });
    return {
      name: 'Treasury',
      columns: [
        { key: 'date', header: 'Date', width: 12 },
        { key: 'type', header: 'Operation', width: 18 },
        { key: 'from', header: 'From', width: 34 },
        { key: 'to', header: 'To', width: 34 },
        { key: 'amount', header: 'Amount (TND)', width: 15, money: true },
        { key: 'person', header: 'Person', width: 22 },
        { key: 'nature', header: 'Kind', width: 12 },
        { key: 'description', header: 'Description', width: 40 },
        { key: 'by', header: 'Done by', width: 20 },
        { key: 'reversed', header: 'Reversed on', width: 20 },
      ],
      rows: rows.map((m) => ({
        date: day(m.date),
        type: label(m.type),
        from: m.fromAccount?.name ?? '',
        to: m.toAccount?.name ?? '',
        amount: money(m.amount),
        person: m.person?.fullName ?? '',
        nature: label(m.nature),
        description: m.description ?? '',
        by: m.createdBy.fullName,
        reversed: when(m.reversedAt),
      })),
    };
  }

  // ── People and their balances at the end of the period ──
  private async people(q: ExportQueryDto): Promise<SheetSpec> {
    const keys = [
      'MEMBER_HELD_FUNDS',
      'OWED_TO_MEMBERS',
      'MEMBER_ADVANCES',
    ] as const;
    const accounts = await this.prisma.chartOfAccount.findMany({
      where: { systemKey: { in: [...keys] } },
    });
    const sums = await this.prisma.journalLine.groupBy({
      by: ['personId', 'accountId'],
      where: {
        accountId: { in: accounts.map((a) => a.id) },
        personId: q.personId ?? { not: null },
        entry: { entryDate: { lte: parseDateOnly(q.dateTo) } },
      },
      _sum: { debit: true, credit: true },
    });
    const balance = (personId: string, key: (typeof keys)[number]) => {
      const a = accounts.find((x) => x.systemKey === key);
      const s = sums.find(
        (x) => x.personId === personId && x.accountId === a?.id,
      );
      if (!a || !s) return ZERO;
      const d = s._sum.debit ?? ZERO;
      const c = s._sum.credit ?? ZERO;
      return a.normalBalance === 'DEBIT' ? d.minus(c) : c.minus(d);
    };
    const people = await this.prisma.person.findMany({
      where: { id: q.personId },
      orderBy: [{ type: 'asc' }, { fullName: 'asc' }],
    });
    return {
      name: 'People',
      intro: ['People and their balances', `On ${q.dateTo}`],
      columns: [
        { key: 'name', header: 'Name', width: 30 },
        { key: 'type', header: 'Type', width: 14 },
        { key: 'held', header: 'Holds LC money (TND)', width: 20, money: true },
        { key: 'owed', header: 'LC owes them (TND)', width: 20, money: true },
        {
          key: 'advance',
          header: 'Open advance (TND)',
          width: 20,
          money: true,
        },
        { key: 'email', header: 'Email', width: 28 },
        { key: 'phone', header: 'Phone', width: 16 },
        { key: 'active', header: 'Active', width: 8 },
      ],
      rows: people.map((p) => ({
        name: p.fullName,
        type: label(p.type),
        held: money(balance(p.id, 'MEMBER_HELD_FUNDS')),
        owed: money(balance(p.id, 'OWED_TO_MEMBERS')),
        advance: money(balance(p.id, 'MEMBER_ADVANCES')),
        email: p.email ?? '',
        phone: p.phone ?? '',
        active: p.isActive ? 'Yes' : 'No',
      })),
    };
  }

  // ── Exchange participants of the period (APD month for OGX, realization month for ICX) ──
  private async exchange(q: ExportQueryDto): Promise<SheetSpec> {
    const gte = parseDateOnly(q.dateFrom);
    const lt = new Date(parseDateOnly(q.dateTo).getTime() + 2 * 86_400_000);
    const all = await this.prisma.exchangeParticipant.findMany({
      where: {
        direction: q.direction,
        personId: q.personId,
        OR: [
          {
            direction: 'OGX',
            dateApproved: { gte: new Date(gte.getTime() - 86_400_000), lt },
          },
          {
            direction: 'ICX',
            dateRealized: { gte: new Date(gte.getTime() - 86_400_000), lt },
          },
        ],
      },
      include: {
        collection: {
          include: {
            payments: { select: { amount: true, reversedAt: true } },
            contractHolder: { select: { fullName: true } },
          },
        },
      },
      orderBy: [{ direction: 'asc' }, { fullName: 'asc' }],
    });
    // Tunis calendar day of the APD / realization, inside the period.
    const inPeriod = all.filter((p) => {
      const d = p.direction === 'OGX' ? p.dateApproved : p.dateRealized;
      if (!d) return false;
      const local = d.toLocaleDateString('en-CA', { timeZone: 'Africa/Tunis' });
      return local >= q.dateFrom && local <= q.dateTo;
    });
    return {
      name: 'Exchange',
      columns: [
        { key: 'name', header: 'Participant', width: 28 },
        { key: 'app', header: 'Application ID', width: 15 },
        { key: 'direction', header: 'Direction', width: 15 },
        { key: 'product', header: 'Product', width: 9 },
        { key: 'duration', header: 'Duration', width: 9 },
        { key: 'date', header: 'APD / realization', width: 16 },
        { key: 'gis', header: 'GIS status', width: 14 },
        { key: 'due', header: 'Amount due (TND)', width: 17, money: true },
        { key: 'paid', header: 'Paid (TND)', width: 15, money: true },
        { key: 'left', header: 'Left (TND)', width: 15, money: true },
        { key: 'status', header: 'Payment', width: 14 },
        { key: 'contract', header: 'Contract signed', width: 15 },
        { key: 'holder', header: 'Contract kept by', width: 22 },
        { key: 'reported', header: 'Reported to the DM', width: 18 },
        { key: 'opportunity', header: 'Opportunity', width: 36 },
      ],
      rows: inPeriod.map((p) => {
        const c = p.collection;
        const a = collectionAmounts(
          c?.expectedAmount ?? null,
          c?.payments ?? [],
          !!c?.reapprovedAt,
        );
        return {
          name: p.fullName,
          app: p.applicationId,
          direction: label(p.direction),
          product: label(p.category),
          duration: label(p.duration),
          date: day(p.direction === 'OGX' ? p.dateApproved : p.dateRealized),
          gis: p.gisStatus,
          due: a.expected,
          paid: a.paid,
          left: a.outstanding,
          status: label(a.status),
          contract:
            c?.contractSigned == null ? '' : c.contractSigned ? 'Yes' : 'No',
          holder: c?.contractHolder?.fullName ?? '',
          reported: c?.reapprovedAt ? (c.reportedToNc ? 'Yes' : 'No') : '',
          opportunity: p.opportunityTitle ?? '',
        };
      }),
    };
  }

  private async exchangePayments(
    q: ExportQueryDto,
    range: { gte: Date; lte: Date },
  ): Promise<SheetSpec> {
    const methodOf = q.location === 'PETTY_CASH' ? 'CASH' : q.location;
    const rows = await this.prisma.exchangePayment.findMany({
      where: {
        date: range,
        method: methodOf,
        collectedByMemberId: q.personId,
        collection: q.direction
          ? { participant: { direction: q.direction } }
          : undefined,
      },
      include: {
        collection: {
          select: {
            participant: {
              select: { fullName: true, category: true, direction: true },
            },
          },
        },
        collectedByMember: { select: { fullName: true } },
        createdBy: { select: { fullName: true } },
      },
      orderBy: [{ date: 'asc' }, { createdAt: 'asc' }],
    });
    return {
      name: 'Exchange payments',
      columns: [
        { key: 'date', header: 'Date', width: 12 },
        { key: 'participant', header: 'Participant', width: 28 },
        { key: 'product', header: 'Product', width: 9 },
        { key: 'amount', header: 'Amount (TND)', width: 15, money: true },
        { key: 'method', header: 'Paid with', width: 12 },
        { key: 'collectedBy', header: 'Collected by', width: 22 },
        { key: 'description', header: 'Description', width: 36 },
        { key: 'by', header: 'Recorded by', width: 20 },
        { key: 'reversed', header: 'Reversed on', width: 20 },
        { key: 'reason', header: 'Reversal reason', width: 30 },
      ],
      rows: rows.map((p) => ({
        date: day(p.date),
        participant: p.collection.participant.fullName,
        product: label(p.collection.participant.category),
        amount: money(p.amount),
        method: label(p.method),
        collectedBy: p.collectedByMember?.fullName ?? '',
        description: p.description ?? '',
        by: p.createdBy.fullName,
        reversed: when(p.reversedAt),
        reason: p.reversalReason ?? '',
      })),
    };
  }

  // ── DM (National Committee) months and payments ──
  private async dm(q: ExportQueryDto): Promise<[SheetSpec, SheetSpec]> {
    const from = parseDateOnly(`${q.dateFrom.slice(0, 7)}-01`);
    const payables = await this.prisma.ncPayable.findMany({
      where: { month: { gte: from, lte: parseDateOnly(q.dateTo) } },
      include: {
        lines: true,
        payments: {
          include: { createdBy: { select: { fullName: true } } },
          orderBy: { date: 'asc' },
        },
      },
      orderBy: { month: 'asc' },
    });
    const monthRows = payables.map((p) => {
      const paid = p.payments
        .filter((x) => !x.reversedAt)
        .reduce((s, x) => s.plus(x.amount), ZERO);
      const count = (c: string) =>
        p.lines
          .filter((l) => l.component === c)
          .reduce((s, l) => s + l.count, 0);
      return {
        month: formatDateOnly(p.month).slice(0, 7),
        fixed: money(
          p.lines.find((l) => l.component === 'FIXED')?.amount ?? ZERO,
        ),
        apds: count('OGV') + count('OGTA') + count('OGTE'),
        realizations: count('IGV') + count('IGTA') + count('IGTE'),
        total: money(p.total),
        paid: money(paid),
        left: money(Prisma.Decimal.max(p.total.minus(paid), ZERO)),
        payBy: day(p.dueDate),
        calculated: when(p.calculatedAt),
      };
    });
    const paymentRows = payables.flatMap((p) =>
      p.payments.map((x) => ({
        month: formatDateOnly(p.month).slice(0, 7),
        date: day(x.date),
        amount: money(x.amount),
        from: label(x.location),
        description: x.description ?? '',
        by: x.createdBy.fullName,
        reversed: when(x.reversedAt),
        reason: x.reversalReason ?? '',
      })),
    );
    return [
      {
        name: 'DM months',
        columns: [
          { key: 'month', header: 'Month', width: 10 },
          { key: 'fixed', header: 'Fixed (TND)', width: 14, money: true },
          { key: 'apds', header: 'APDs', width: 8 },
          { key: 'realizations', header: 'Realizations', width: 12 },
          { key: 'total', header: 'Amount due (TND)', width: 17, money: true },
          { key: 'paid', header: 'Paid (TND)', width: 15, money: true },
          { key: 'left', header: 'Left (TND)', width: 15, money: true },
          { key: 'payBy', header: 'Pay by', width: 12 },
          { key: 'calculated', header: 'Calculated on', width: 20 },
        ],
        rows: monthRows,
      },
      {
        name: 'DM payments',
        columns: [
          { key: 'month', header: 'For month', width: 10 },
          { key: 'date', header: 'Paid on', width: 12 },
          { key: 'amount', header: 'Amount (TND)', width: 15, money: true },
          { key: 'from', header: 'Paid from', width: 12 },
          { key: 'description', header: 'Description', width: 36 },
          { key: 'by', header: 'Recorded by', width: 20 },
          { key: 'reversed', header: 'Reversed on', width: 20 },
          { key: 'reason', header: 'Reversal reason', width: 30 },
        ],
        rows: paymentRows,
      },
    ];
  }

  // ── To-Do (due in the period, or created in it when there is no due date) ──
  private async todos(
    q: ExportQueryDto,
    range: { gte: Date; lte: Date },
  ): Promise<SheetSpec> {
    const rows = await this.prisma.todoItem.findMany({
      where: {
        personId: q.personId,
        OR: [
          { dueDate: range },
          {
            dueDate: null,
            createdAt: {
              gte: range.gte,
              lt: new Date(range.lte.getTime() + 86_400_000),
            },
          },
        ],
      },
      include: {
        responsibleUser: { select: { fullName: true } },
        person: { select: { fullName: true } },
        suggestedAccount: { select: { name: true } },
      },
      orderBy: [{ dueDate: 'asc' }, { createdAt: 'asc' }],
    });
    return {
      name: 'To-Do',
      columns: [
        { key: 'title', header: 'Title', width: 36 },
        { key: 'status', header: 'Status', width: 12 },
        { key: 'priority', header: 'Priority', width: 10 },
        { key: 'due', header: 'Due', width: 12 },
        { key: 'responsible', header: 'Responsible', width: 20 },
        { key: 'person', header: 'Person', width: 22 },
        { key: 'amount', header: 'Expected (TND)', width: 15, money: true },
        { key: 'account', header: 'Suggested account', width: 40 },
        { key: 'details', header: 'Details', width: 40 },
        { key: 'done', header: 'Done on', width: 20 },
      ],
      rows: rows.map((t) => ({
        title: t.title,
        status: label(t.status),
        priority: label(t.priority),
        due: day(t.dueDate),
        responsible: t.responsibleUser.fullName,
        person: t.person?.fullName ?? '',
        amount: money(t.expectedAmount),
        account: t.suggestedAccount?.name ?? '',
        details: t.description ?? '',
        done: when(t.completedAt),
      })),
    };
  }

  // ── Chart of Accounts ──
  private async accounts(): Promise<SheetSpec> {
    const rows = await this.prisma.chartOfAccount.findMany({
      include: { parent: { select: { name: true } } },
      orderBy: { sortOrder: 'asc' },
    });
    return {
      name: 'Accounts',
      columns: [
        { key: 'name', header: 'Account', width: 56 },
        { key: 'section', header: 'Section', width: 22 },
        { key: 'group', header: 'Group', width: 36 },
        { key: 'postable', header: 'Used in records', width: 15 },
        { key: 'budget', header: 'In the budget', width: 13 },
        { key: 'active', header: 'Active', width: 8 },
      ],
      rows: rows.map((a) => ({
        name: a.name,
        section: label(a.classification),
        group: a.parent?.name ?? '',
        postable: a.isPostable ? 'Yes' : 'No',
        budget: a.isBudgetable ? 'Yes' : 'No',
        active: a.isActive ? 'Yes' : 'No',
      })),
    };
  }
}
