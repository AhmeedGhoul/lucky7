import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { JournalSourceType, PersonType, Prisma } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { AppModule } from '../src/app.module';
import { LedgerService } from '../src/ledger/ledger.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { pnlTotals } from './helpers';

/**
 * Spec §3.3 worked examples, posted through the real LedgerService into a real Postgres,
 * plus checks that the database itself rejects invalid ledger data.
 */
describe('Ledger (e2e)', () => {
  let app: INestApplication;
  let ledger: LedgerService;
  let prisma: PrismaService;
  const acc: Record<string, string> = {};

  const OFFICE = 'LC | Overhead Costs: (Office)';
  const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';
  const day = new Date('2026-11-04');

  const money = (d: Prisma.Decimal) => d.toFixed(3);
  const post = (
    sourceType: JournalSourceType,
    lines: Parameters<LedgerService['postEntry']>[0]['lines'],
  ) =>
    ledger.postEntry({
      entryDate: day,
      description: 'test',
      sourceType,
      sourceId: randomUUID(),
      createdById: null,
      lines,
    });
  const newMember = (fullName: string) =>
    prisma.person.create({ data: { type: PersonType.LC_MEMBER, fullName } });

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    await app.init();
    ledger = app.get(LedgerService);
    prisma = app.get(PrismaService);

    const accounts = await prisma.chartOfAccount.findMany();
    for (const a of accounts) acc[a.systemKey ?? a.name] = a.id;
  });

  afterAll(async () => {
    await app.close();
  });

  describe('spec §3.3 examples never double count', () => {
    it('A: member pays 100 personally, then is reimbursed from Bank 1', async () => {
      const sara = await newMember('Sara');
      const before = await pnlTotals(app);
      const bank1Before = await ledger.accountBalance('BANK_1');

      await post(JournalSourceType.FINANCIAL_EVENT, [
        { accountId: acc[OFFICE], debit: '100' },
        { accountId: acc.OWED_TO_MEMBERS, credit: '100', personId: sara.id },
      ]);
      expect(
        money(
          await ledger.accountBalance('OWED_TO_MEMBERS', { personId: sara.id }),
        ),
      ).toBe('100.000');
      expect(
        money((await pnlTotals(app)).expenses.minus(before.expenses)),
      ).toBe('100.000');
      expect(money(await ledger.accountBalance('BANK_1'))).toBe(
        money(bank1Before),
      ); // treasury untouched

      await post(JournalSourceType.PAYMENT_MOVEMENT, [
        { accountId: acc.OWED_TO_MEMBERS, debit: '100', personId: sara.id },
        { accountId: acc.BANK_1, credit: '100' },
      ]);
      expect(
        money(
          await ledger.accountBalance('OWED_TO_MEMBERS', { personId: sara.id }),
        ),
      ).toBe('0.000');
      expect(
        money((await ledger.accountBalance('BANK_1')).minus(bank1Before)),
      ).toBe('-100.000');
      // Still 100, not 200: the reimbursement has no P&L line.
      expect(
        money((await pnlTotals(app)).expenses.minus(before.expenses)),
      ).toBe('100.000');
    });

    it('B: member collects 150 income, then hands it over to Petty Cash', async () => {
      const ali = await newMember('Ali');
      const before = await pnlTotals(app);
      const pettyBefore = await ledger.accountBalance('PETTY_CASH');

      await post(JournalSourceType.FINANCIAL_EVENT, [
        { accountId: acc.MEMBER_HELD_FUNDS, debit: '150', personId: ali.id },
        { accountId: acc[IGTA_FEE], credit: '150' },
      ]);
      expect(
        money(
          await ledger.accountBalance('MEMBER_HELD_FUNDS', {
            personId: ali.id,
          }),
        ),
      ).toBe('150.000');
      expect(money(await ledger.accountBalance('PETTY_CASH'))).toBe(
        money(pettyBefore),
      );

      await post(JournalSourceType.PAYMENT_MOVEMENT, [
        { accountId: acc.PETTY_CASH, debit: '150' },
        { accountId: acc.MEMBER_HELD_FUNDS, credit: '150', personId: ali.id },
      ]);
      expect(
        money(
          await ledger.accountBalance('MEMBER_HELD_FUNDS', {
            personId: ali.id,
          }),
        ),
      ).toBe('0.000');
      expect(
        money((await ledger.accountBalance('PETTY_CASH')).minus(pettyBefore)),
      ).toBe('150.000');
      // Income counted once.
      expect(
        money((await pnlTotals(app)).grossRevenue.minus(before.grossRevenue)),
      ).toBe('150.000');
    });

    it('C: transfer 200 Bank 1 → Bank 2 has no P&L effect; confirmed shortage of 50 is one loss', async () => {
      const before = await pnlTotals(app);
      const [b1, b2, petty] = await Promise.all(
        ['BANK_1', 'BANK_2', 'PETTY_CASH'].map((k) => ledger.accountBalance(k)),
      );

      await post(JournalSourceType.PAYMENT_MOVEMENT, [
        { accountId: acc.BANK_2, debit: '200' },
        { accountId: acc.BANK_1, credit: '200' },
      ]);
      expect(money((await ledger.accountBalance('BANK_1')).minus(b1))).toBe(
        '-200.000',
      );
      expect(money((await ledger.accountBalance('BANK_2')).minus(b2))).toBe(
        '200.000',
      );
      expect(money((await pnlTotals(app)).net)).toBe(money(before.net));

      await post(JournalSourceType.RECONCILIATION, [
        { accountId: acc.CASH_SHORTAGE, debit: '50' },
        { accountId: acc.PETTY_CASH, credit: '50' },
      ]);
      expect(
        money((await ledger.accountBalance('PETTY_CASH')).minus(petty)),
      ).toBe('-50.000');
      expect(
        money((await pnlTotals(app)).expenses.minus(before.expenses)),
      ).toBe('50.000');
    });
  });

  describe('service safeguards', () => {
    it('posting the same source document twice is rejected (409)', async () => {
      const sourceId = randomUUID();
      const input = {
        entryDate: day,
        description: 'once',
        sourceType: JournalSourceType.PAYMENT_MOVEMENT,
        sourceId,
        createdById: null,
        lines: [
          { accountId: acc.BANK_2, debit: '10' },
          { accountId: acc.BANK_1, credit: '10' },
        ],
      };
      await ledger.postEntry(input);
      await expect(ledger.postEntry(input)).rejects.toMatchObject({
        status: 409,
        message: 'This source document has already been posted',
      });
    });

    it('a reversal cancels the original exactly once, and is audited', async () => {
      const before = await pnlTotals(app);
      const entry = await post(JournalSourceType.FINANCIAL_EVENT, [
        { accountId: acc[OFFICE], debit: '30' },
        { accountId: acc.BANK_1, credit: '30' },
      ]);
      await ledger.reverseEntry(entry.id, 'Entered twice by mistake', null);
      expect(money((await pnlTotals(app)).expenses)).toBe(
        money(before.expenses),
      );

      await expect(
        ledger.reverseEntry(entry.id, 'again', null),
      ).rejects.toMatchObject({ status: 409 });
      const audit = await prisma.auditLog.findMany({
        where: { entityId: entry.id },
      });
      expect(audit.map((a) => a.action).sort()).toEqual([
        'journal_entry.posted',
        'journal_entry.reversed',
      ]);
    });

    it('rejects lines on person-tracked accounts without a person, and on group nodes', async () => {
      await expect(
        post(JournalSourceType.FINANCIAL_EVENT, [
          { accountId: acc[OFFICE], debit: '5' },
          { accountId: acc.OWED_TO_MEMBERS, credit: '5' },
        ]),
      ).rejects.toMatchObject({ status: 400 });
      await expect(
        post(JournalSourceType.FINANCIAL_EVENT, [
          { accountId: acc['LC | Overhead Costs'], debit: '5' },
          { accountId: acc.BANK_1, credit: '5' },
        ]),
      ).rejects.toMatchObject({ status: 400 });
    });
  });

  describe('database-level guards (bypassing the service)', () => {
    const insertEntry = (id: string) =>
      prisma.$executeRaw`INSERT INTO journal_entries (id, "entryDate", description, "sourceType", "sourceId")
        VALUES (${id}::uuid, '2026-11-04', 'raw', 'FINANCIAL_EVENT', gen_random_uuid())`;
    const insertLine = (
      entryId: string,
      accountId: string,
      debit: string,
      credit: string,
    ) =>
      prisma.$executeRaw`INSERT INTO journal_lines (id, "entryId", "accountId", debit, credit)
        VALUES (gen_random_uuid(), ${entryId}::uuid, ${accountId}::uuid, ${debit}::numeric, ${credit}::numeric)`;

    it('an unbalanced entry is refused at COMMIT', async () => {
      const id = randomUUID();
      await expect(
        prisma.$transaction([
          insertEntry(id),
          insertLine(id, acc[OFFICE], '100', '0'),
          insertLine(id, acc.BANK_1, '0', '90'),
        ]),
      ).rejects.toThrow(/unbalanced/);
      expect(await prisma.journalEntry.count({ where: { id } })).toBe(0);
    });

    it('an entry with a single line is refused', async () => {
      const id = randomUUID();
      await expect(
        prisma.$transaction([
          insertEntry(id),
          insertLine(id, acc[OFFICE], '1', '0'),
        ]),
      ).rejects.toThrow(/at least 2/);
    });

    it('a line with both debit and credit is refused', async () => {
      const id = randomUUID();
      await expect(
        prisma.$transaction([
          insertEntry(id),
          insertLine(id, acc[OFFICE], '5', '5'),
          insertLine(id, acc.BANK_1, '0', '0'),
        ]),
      ).rejects.toThrow(/one_side_positive/);
    });

    it('posted lines and entries cannot be updated or deleted', async () => {
      const entry = await post(JournalSourceType.FINANCIAL_EVENT, [
        { accountId: acc[OFFICE], debit: '1' },
        { accountId: acc.BANK_1, credit: '1' },
      ]);
      await expect(
        prisma.journalLine.update({
          where: { id: entry.lines[0].id },
          data: { debit: '999' },
        }),
      ).rejects.toThrow(/immutable/);
      await expect(
        prisma.journalLine.delete({ where: { id: entry.lines[0].id } }),
      ).rejects.toThrow(/immutable/);
      await expect(
        prisma.journalEntry.delete({ where: { id: entry.id } }),
      ).rejects.toThrow(/immutable/);
      await expect(
        prisma.$executeRaw`TRUNCATE journal_lines CASCADE`,
      ).rejects.toThrow(/immutable/);
    });

    it('the audit log cannot be edited', async () => {
      const row = await prisma.auditLog.findFirstOrThrow();
      await expect(
        prisma.auditLog.update({
          where: { id: row.id },
          data: { action: 'tampered' },
        }),
      ).rejects.toThrow(/immutable/);
    });
  });
});
