/**
 * Demo data for one LC, created THROUGH THE SERVICES (journal entries, audit rows, business rules),
 * never with raw inserts of business records.
 *
 *   npm run seed:demo             # refuses if demo data already exists
 *   npm run seed:demo -- --reset  # wipes the whole (non-production) database first, then seeds
 *   npm run seed:demo -- --if-missing  # seeds only if demo data is absent, else exits OK (Docker)
 *
 * Refuses to run when NODE_ENV=production.
 * The ledger is append-only (DB triggers block DELETE/TRUNCATE), so "reset" means
 * `prisma migrate reset`: the database is recreated and the Chart of Accounts re-seeded.
 */
import { INestApplicationContext } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import {
  AuditSource,
  PaymentSource as S,
  PersonType,
  Prisma,
  Role,
  TransactionStatus,
  TransactionType as T,
} from '@prisma/client';
import { execSync } from 'node:child_process';
import { AppModule } from '../src/app.module';
import type { AuthUser } from '../src/auth/auth.types';
import { PasswordService } from '../src/auth/password.service';
import { formatDateOnly, parseDateOnly, todayIn } from '../src/common/dates';
import { PeopleService } from '../src/people/people.service';
import { PersonStatementService } from '../src/people/person-statement.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { PnlService } from '../src/reports/pnl.service';
import { SemestersService } from '../src/semesters/semesters';
import { TransactionsService } from '../src/transactions/transactions.service';
import { ReconciliationService } from '../src/treasury/reconciliation.service';
import { TreasuryService } from '../src/treasury/treasury.service';
import { UsersService } from '../src/users/users.service';

export const DEMO_VP_EMAIL = 'vp.demo@finbardo.local';
export const DEMO_FM_EMAIL = 'fm.demo@finbardo.local';
export const DEMO_PASSWORD = 'demo-password-2026';

type Loc = 'BANK_1' | 'BANK_2' | 'PETTY_CASH';

/** Date `n` days before today (Tunis), as YYYY-MM-DD. */
function daysAgo(today: string, n: number): string {
  const d = parseDateOnly(today);
  d.setUTCDate(d.getUTCDate() - n);
  return formatDateOnly(d);
}

/** Semester 1 runs Sep–Jan, Semester 2 Feb–Aug (dates of the current one around `today`). */
function currentSemester(today: string) {
  const [y, m] = today.split('-').map((p) => parseInt(p, 10));
  if (m >= 9 || m === 1) {
    const start = m === 1 ? y - 1 : y;
    return {
      label: `Semester 1 ${start}/${String((start + 1) % 100).padStart(2, '0')}`,
      startDate: `${start}-09-01`,
      endDate: `${start + 1}-01-31`,
    };
  }
  return {
    label: `Semester 2 ${y - 1}/${String(y % 100).padStart(2, '0')}`,
    startDate: `${y}-02-01`,
    endDate: `${y}-08-31`,
  };
}

const MEMBERS = [
  'Amira Ben Salah',
  'Youssef Trabelsi',
  'Hamza Gharbi',
  'Sarra Jlassi',
  'Mehdi Bouazizi',
  'Ines Khelifi',
  'Khalil Mansouri',
  'Nour Ayari',
  'Rania Chaabane',
  'Aziz Hammami',
] as const;

const OTHERS = [
  'Dar Zitouna Guesthouse',
  'Imprimerie El Amal',
  'Tunis Tech Hub SARL',
  'Café Sidi Bou',
  'Transport Ben Romdhane',
  'Leila Ferchichi',
  'Omar Baccouche',
  'Yasmine Dridi',
  'Skander Mejri',
  'Librairie Al Kitab',
  "Banque de l'Avenir",
  'AIESEC in Tunisia (National Committee)',
] as const;

export interface DemoSummary {
  semesterId: string;
  personIds: Record<string, string>;
}

export async function demoDataExists(
  app: INestApplicationContext,
): Promise<boolean> {
  const prisma = app.get(PrismaService);
  return (await prisma.user.count({ where: { email: DEMO_VP_EMAIL } })) > 0;
}

export async function runDemoSeed(
  app: INestApplicationContext,
): Promise<DemoSummary> {
  const prisma = app.get(PrismaService);
  const users = app.get(UsersService);
  const people = app.get(PeopleService);
  const semesters = app.get(SemestersService);
  const tx = app.get(TransactionsService);
  const treasury = app.get(TreasuryService);
  const recon = app.get(ReconciliationService);

  if ((await prisma.chartOfAccount.count()) === 0) {
    throw new Error(
      'Chart of Accounts is empty: run `npm run prisma:seed` first',
    );
  }
  const today = todayIn(new Date());
  const day = (n: number) => daysAgo(today, n);

  // ── Users. The first VP has no one to create them, so it is bootstrapped like
  //    prisma/create-user.ts (direct insert + SYSTEM audit row). Everything else uses services.
  const passwordHash = await app.get(PasswordService).hash(DEMO_PASSWORD);
  const vpRow = await prisma.$transaction(async (db) => {
    const u = await db.user.create({
      data: {
        email: DEMO_VP_EMAIL,
        fullName: 'Amira Ben Salah',
        role: Role.VP_FINANCE,
        passwordHash,
      },
    });
    await db.auditLog.create({
      data: {
        action: 'user.created',
        entityType: 'User',
        entityId: u.id,
        after: { email: u.email, fullName: u.fullName, role: u.role },
        source: AuditSource.SYSTEM,
      },
    });
    return u;
  });
  const vpUser: AuthUser = {
    id: vpRow.id,
    email: vpRow.email,
    fullName: vpRow.fullName,
    role: vpRow.role,
  };
  const vp = { user: vpUser, ip: null };
  const fmPublic = await users.create(
    {
      email: DEMO_FM_EMAIL,
      fullName: 'Youssef Trabelsi',
      role: Role.FINANCE_MANAGER,
      password: DEMO_PASSWORD,
    },
    { id: vpUser.id, ip: null },
  );
  const fm = {
    user: {
      id: fmPublic.id,
      email: fmPublic.email,
      fullName: fmPublic.fullName,
      role: fmPublic.role,
    },
    ip: null,
    // The demo history is what the VP already approved (V17): it applies directly.
    approvedById: vpUser.id,
  };

  // ── Semester
  const semester = await semesters.create(currentSemester(today), vp);

  // ── People
  const p: Record<string, string> = {};
  for (const fullName of MEMBERS) {
    const slug = fullName.toLowerCase().replace(/[^a-z]+/g, '.');
    p[fullName] = (
      await people.create(
        {
          type: PersonType.LC_MEMBER,
          fullName,
          email: `${slug}@aiesec.demo`,
        },
        vp,
      )
    ).id;
  }
  for (const fullName of OTHERS) {
    p[fullName] = (
      await people.create({ type: PersonType.OTHER, fullName }, fm)
    ).id;
  }

  // ── Accounts by name
  const acc = async (name: string) =>
    (
      await prisma.chartOfAccount.findUniqueOrThrow({
        where: { name: `LC | ${name}` },
      })
    ).id;

  const income = async (
    actor: typeof vp,
    o: {
      d: number;
      amount: string;
      account: string;
      source?: S;
      payer?: string;
      member?: string;
      description: string;
      status?: TransactionStatus;
    },
  ) =>
    tx.create(
      {
        type: T.INCOME,
        date: day(o.d),
        amount: o.amount,
        accountId: await acc(o.account),
        paymentSource: o.source,
        payerId: o.payer ? p[o.payer] : undefined,
        receivedByMemberId: o.member ? p[o.member] : undefined,
        description: o.description,
        status: (o.status ?? TransactionStatus.DONE) as 'DONE',
      },
      actor,
    );

  const expense = async (
    actor: typeof vp,
    o: {
      d: number;
      amount: string;
      account: string;
      source?: S;
      payee?: string;
      member?: string;
      description: string;
      status?: TransactionStatus;
    },
  ) =>
    tx.create(
      {
        type: T.EXPENSE,
        date: day(o.d),
        amount: o.amount,
        accountId: await acc(o.account),
        paymentSource: o.source,
        payeeId: o.payee ? p[o.payee] : undefined,
        paidByMemberId: o.member ? p[o.member] : undefined,
        description: o.description,
        status: (o.status ?? TransactionStatus.DONE) as 'DONE',
      },
      actor,
    );

  // ── Opening balances (VP only)
  const opening: [Loc, string][] = [
    ['BANK_1', '4500.000'],
    ['BANK_2', '1800.000'],
    ['PETTY_CASH', '350.000'],
  ];
  for (const [location, amount] of opening) {
    await treasury.openingBalance({ location, amount, date: day(58) }, vp);
  }

  // ── Activity, oldest first (so no balance ever goes below zero)
  await income(vp, {
    d: 56,
    amount: '1200.000',
    account: 'Direct Revenue: iGV Partner Fee',
    source: S.BANK_1,
    payer: 'Dar Zitouna Guesthouse',
    description: 'iGV partner fee — summer project',
  });
  await expense(fm, {
    d: 55,
    amount: '18.500',
    account: 'Bank Fees',
    source: S.BANK_1,
    payee: "Banque de l'Avenir",
    description: 'Monthly bank fees (September)',
  });
  await expense(fm, {
    d: 54,
    amount: '64.000',
    account: 'Overhead Costs: (Office)',
    source: S.PETTY_CASH,
    payee: 'Librairie Al Kitab',
    description: 'Office supplies',
  });
  await income(fm, {
    d: 53,
    amount: '450.000',
    account: 'Direct Revenue: oGV Program Fee',
    source: S.MEMBER_HELD,
    payer: 'Leila Ferchichi',
    member: 'Sarra Jlassi',
    description: 'oGV program fee collected in cash',
  });
  const hamza1 = await expense(fm, {
    d: 52,
    amount: '45.000',
    account: 'Direct Costs: iGV Marketing',
    source: S.PERSONAL_FUNDS,
    payee: 'Imprimerie El Amal',
    member: 'Hamza Gharbi',
    description: 'Flyers for iGV info session',
  });
  await income(vp, {
    d: 50,
    amount: '850.000',
    account: 'Direct Revenue: iGTa Partner Fee',
    source: S.BANK_2,
    payer: 'Tunis Tech Hub SARL',
    description: 'iGTa partner fee — software intern',
  });
  await expense(fm, {
    d: 49,
    amount: '120.000',
    account: 'Overhead Costs: (HR)',
    source: S.PETTY_CASH,
    payee: 'Café Sidi Bou',
    description: 'Team building breakfast',
  });
  await income(fm, {
    d: 47,
    amount: '450.000',
    account: 'Direct Revenue: oGV Program Fee',
    source: S.MEMBER_HELD,
    payer: 'Omar Baccouche',
    member: 'Sarra Jlassi',
    description: 'oGV program fee collected in cash',
  });
  const hamza2 = await expense(fm, {
    d: 46,
    amount: '78.250',
    account: 'Project Mgt Costs: Partnership Logistics',
    source: S.PERSONAL_FUNDS,
    payee: 'Transport Ben Romdhane',
    member: 'Hamza Gharbi',
    description: 'Taxi to partner meetings',
  });
  await expense(vp, {
    d: 45,
    amount: '350.000',
    account: 'Entity Affiliation Fee Costs: Fixed Payment',
    source: S.BANK_1,
    payee: 'AIESEC in Tunisia (National Committee)',
    description: 'National fixed payment (first instalment)',
  });
  await income(vp, {
    d: 44,
    amount: '600.000',
    account: 'Direct Revenue: iGV Accommodation Fee',
    source: S.BANK_1,
    payer: 'Dar Zitouna Guesthouse',
    description: 'Accommodation fee for 2 EPs',
  });
  await treasury.transfer(
    {
      fromLocation: 'BANK_1',
      toLocation: 'PETTY_CASH',
      amount: '400.000',
      date: day(42),
      description: 'Petty cash top-up',
    },
    vp,
  );
  await expense(fm, {
    d: 41,
    amount: '95.000',
    account: 'Direct Costs: oGV Marketing',
    source: S.PETTY_CASH,
    payee: 'Imprimerie El Amal',
    description: 'oGV roll-up banner',
  });
  await expense(fm, {
    d: 40,
    amount: '210.000',
    account: 'Direct Costs: iGV Accommodation',
    source: S.BANK_1,
    payee: 'Dar Zitouna Guesthouse',
    description: 'EP accommodation — first week',
  });
  await income(fm, {
    d: 39,
    amount: '60.000',
    account: 'EwA Revenue: YouthSpeak Participant Fee',
    source: S.MEMBER_HELD,
    payer: 'Yasmine Dridi',
    member: 'Mehdi Bouazizi',
    description: 'YouthSpeak Forum ticket',
  });
  await income(fm, {
    d: 38,
    amount: '60.000',
    account: 'EwA Revenue: YouthSpeak Participant Fee',
    source: S.MEMBER_HELD,
    payer: 'Skander Mejri',
    member: 'Mehdi Bouazizi',
    description: 'YouthSpeak Forum ticket',
  });
  await treasury.handover(
    {
      memberId: p['Sarra Jlassi'],
      toLocation: 'BANK_2',
      amount: '900.000',
      date: day(37),
      description: 'Handover of collected oGV fees',
    },
    fm,
  );
  await expense(fm, {
    d: 36,
    amount: '32.000',
    account: 'Overhead Costs: (HR)',
    source: S.PERSONAL_FUNDS,
    payee: 'Café Sidi Bou',
    member: 'Hamza Gharbi',
    description: 'Snacks for LC meeting',
  });
  await income(vp, {
    d: 35,
    amount: '1500.000',
    account: 'EwA Revenue: YouthSpeak Partner Fee',
    source: S.BANK_2,
    payer: 'Tunis Tech Hub SARL',
    description: 'YouthSpeak Forum main sponsor',
  });
  await expense(fm, {
    d: 34,
    amount: '19.200',
    account: 'Bank Fees',
    source: S.BANK_2,
    payee: "Banque de l'Avenir",
    description: 'Bank 2 fees',
  });
  await treasury.transfer(
    {
      fromLocation: 'BANK_1',
      toLocation: 'BANK_2',
      amount: '1000.000',
      date: day(32),
      description: 'Move funds to event account',
    },
    vp,
  );
  await treasury.reimbursement(
    {
      memberId: p['Hamza Gharbi'],
      fromLocation: 'PETTY_CASH',
      expenses: [{ transactionId: hamza1.id }, { transactionId: hamza2.id }],
      date: day(31),
      description: 'Reimburse flyers and taxi',
    },
    fm,
  );
  await expense(vp, {
    d: 30,
    amount: '420.000',
    account: 'Overhead Costs: (National Conf. Travelling)',
    source: S.BANK_1,
    payee: 'Transport Ben Romdhane',
    description: 'Bus to national conference',
  });
  await expense(fm, {
    d: 29,
    amount: '110.000',
    account: 'Overhead Costs: PR & Branding Costs',
    source: S.PERSONAL_FUNDS,
    payee: 'Imprimerie El Amal',
    member: 'Ines Khelifi',
    description: 'Branded t-shirts (sample batch)',
  });
  await income(vp, {
    d: 27,
    amount: '900.000',
    account: 'Direct Revenue: iGV Partner Fee',
    source: S.BANK_1,
    payer: 'Dar Zitouna Guesthouse',
    description: 'iGV partner fee — autumn project',
  });
  await treasury.advance(
    {
      memberId: p['Hamza Gharbi'],
      fromLocation: 'BANK_1',
      amount: '300.000',
      date: day(25),
      description: 'Advance for YouthSpeak venue logistics',
    },
    vp,
  );
  await expense(fm, {
    d: 23,
    amount: '214.500',
    account: 'EwA Costs: YouthSpeak',
    source: S.MEMBER_ADVANCE,
    payee: 'Café Sidi Bou',
    member: 'Hamza Gharbi',
    description: 'YouthSpeak coffee breaks',
  });
  await treasury.advanceReturn(
    {
      memberId: p['Hamza Gharbi'],
      toLocation: 'PETTY_CASH',
      amount: '85.500',
      date: day(22),
      description: 'Unused advance returned',
    },
    fm,
  );
  await expense(fm, {
    d: 21,
    amount: '640.000',
    account: 'EwA Costs: YouthSpeak Marketing',
    source: S.BANK_2,
    payee: 'Imprimerie El Amal',
    description: 'YouthSpeak posters and social ads',
  });
  await income(vp, {
    d: 19,
    amount: '150.000',
    account: 'Direct Revenue: iGV Refunds & Returns (contra account)',
    source: S.BANK_1,
    payer: 'Dar Zitouna Guesthouse',
    description: 'Refund: one EP cancelled',
  });
  await expense(fm, {
    d: 18,
    amount: '48.000',
    account: 'Overhead Costs: (Office)',
    source: S.PETTY_CASH,
    payee: 'Librairie Al Kitab',
    description: 'Printer ink',
  });
  await income(fm, {
    d: 16,
    amount: '300.000',
    account: 'Direct Revenue: oGTa Program Fee',
    source: S.BANK_2,
    payer: 'Yasmine Dridi',
    description: 'oGTa program fee',
  });
  await expense(fm, {
    d: 14,
    amount: '17.800',
    account: 'Bank Fees',
    source: S.BANK_1,
    payee: "Banque de l'Avenir",
    description: 'Monthly bank fees (October)',
  });
  await expense(vp, {
    d: 12,
    amount: '255.000',
    account: 'Entity Affiliation Fee Costs: iGV Royalty',
    source: S.BANK_1,
    payee: 'AIESEC in Tunisia (National Committee)',
    description: 'iGV royalty — Q1 realizations',
  });
  await income(fm, {
    d: 10,
    amount: '85.000',
    account: 'Miscellaneous Revenue',
    source: S.PETTY_CASH,
    payer: 'Omar Baccouche',
    description: 'Sale of old LC merchandise',
  });
  await expense(fm, {
    d: 8,
    amount: '75.000',
    account: 'Overhead Costs: (Planning & LnD)',
    source: S.PETTY_CASH,
    payee: 'Café Sidi Bou',
    description: 'Planning day lunch',
  });

  // Drafts and Pending reminders: never posted.
  await expense(fm, {
    d: 6,
    amount: '180.000',
    account: 'Direct Costs: iGV Quality Cases',
    payee: 'Dar Zitouna Guesthouse',
    description: 'Draft: EP medical transport (receipt missing)',
    status: TransactionStatus.DRAFT,
  });
  await income(fm, {
    d: 5,
    amount: '450.000',
    account: 'Direct Revenue: oGV Program Fee',
    payer: 'Skander Mejri',
    description: 'Draft: oGV fee, waiting for payment proof',
    status: TransactionStatus.DRAFT,
  });
  await expense(fm, {
    d: 4,
    amount: '60.000',
    account: 'Overhead Costs: Other Marketing',
    description: 'Draft: Instagram boost',
    status: TransactionStatus.DRAFT,
  });
  await income(vp, {
    d: 3,
    amount: '1100.000',
    account: 'Direct Revenue: iGTe Partner Fee',
    source: S.BANK_1,
    payer: 'Tunis Tech Hub SARL',
    description: 'Reminder: iGTe partner invoice due',
    status: TransactionStatus.PENDING,
  });
  await expense(vp, {
    d: 2,
    amount: '250.000',
    account: 'Entity Affiliation Fee Costs: oGV Royalty',
    source: S.BANK_1,
    payee: 'AIESEC in Tunisia (National Committee)',
    description: 'Reminder: oGV royalty due end of month',
    status: TransactionStatus.PENDING,
  });
  await expense(fm, {
    d: 2,
    amount: '90.000',
    account: 'Overhead Costs: (Legality)',
    source: S.BANK_2,
    description: 'Reminder: annual association filing fee',
    status: TransactionStatus.PENDING,
  });

  // ── Petty cash count: 12.500 TND short, confirmed by the VP (books a Cash Shortage loss).
  const book = new Prisma.Decimal(
    (await treasury.balances()).locations.PETTY_CASH,
  );
  const reconciliation = await recon.create(
    {
      location: 'PETTY_CASH',
      countedBalance: book.minus('12.500').toFixed(3),
      date: day(1),
      explanation: 'Monthly petty cash count',
    },
    fm,
  );
  await recon.confirmShortage(
    reconciliation.id,
    'Coins missing after the planning day; no receipt found',
    vp,
  );

  return { semesterId: semester.id, personIds: p };
}

// ───────────────────────── Report ─────────────────────────

async function printReport(app: INestApplicationContext, s: DemoSummary) {
  const pnl = await app
    .get(PnlService)
    .report({ period: 'semester', semesterId: s.semesterId });
  const line = (label: string, v: string) =>
    console.log(`  ${label.padEnd(58)} ${v.padStart(12)}`);

  console.log(`\n=== P&L — ${pnl.range.label ?? 'semester'} ===`);
  const section = (
    title: string,
    sec: {
      total: string;
      groups: { accounts: { name: string; amount: string }[] }[];
    },
  ) => {
    console.log(` ${title}`);
    for (const g of sec.groups)
      for (const a of g.accounts) line(a.name.replace(/^LC \| /, ''), a.amount);
    line(`Total ${title.toLowerCase()}`, sec.total);
  };
  section('Revenue', pnl.revenue);
  section('Contra-revenue', pnl.contraRevenue);
  line('NET REVENUE', pnl.netRevenue);
  for (const c of Object.values(pnl.costs))
    if (c.groups.length) section(c.label, c);
  line('TOTAL EXPENSES', pnl.totalExpenses);
  line(`NET RESULT (${pnl.result})`, pnl.net);

  const b = await app.get(TreasuryService).balances();
  console.log('\n=== Treasury balances ===');
  line('Bank Account 1', b.locations.BANK_1);
  line('Bank Account 2', b.locations.BANK_2);
  line('Petty Cash', b.locations.PETTY_CASH);
  line('Treasury total', b.treasuryTotal);
  line('Member-held funds (separate)', b.memberHeldFunds);
  line('Owed to members (separate)', b.owedToMembers);
  line('Member advances (separate)', b.memberAdvances);

  const statements = app.get(PersonStatementService);
  for (const name of ['Hamza Gharbi', 'Dar Zitouna Guesthouse']) {
    const st = await statements.statement(s.personIds[name], {});
    console.log(`\n=== Person statement — ${name} ===`);
    console.log(JSON.stringify({ ...st, history: undefined }, null, 2));
    console.log(' History:');
    for (const h of st.history as unknown as Record<string, unknown>[])
      console.log(`  ${JSON.stringify(h)}`);
  }

  const check = await ledgerCheck(app);
  console.log(
    `\nLedger: ${check.entries} entries, debits ${check.totalDebit} = credits ${check.totalCredit}, unbalanced entries: ${check.unbalanced}`,
  );
}

/** Every journal entry must have sum(debits) = sum(credits). */
export async function ledgerCheck(app: INestApplicationContext) {
  const sums = await app.get(PrismaService).journalLine.groupBy({
    by: ['entryId'],
    _sum: { debit: true, credit: true },
  });
  const zero = new Prisma.Decimal(0);
  const d = (v: Prisma.Decimal | null) => v ?? zero;
  return {
    entries: sums.length,
    unbalanced: sums.filter((r) => !d(r._sum.debit).equals(d(r._sum.credit)))
      .length,
    totalDebit: sums.reduce((t, r) => t.plus(d(r._sum.debit)), zero).toFixed(3),
    totalCredit: sums
      .reduce((t, r) => t.plus(d(r._sum.credit)), zero)
      .toFixed(3),
  };
}

async function main(): Promise<void> {
  if (process.env.NODE_ENV === 'production') {
    throw new Error('seed:demo refuses to run when NODE_ENV=production');
  }
  if (process.argv.includes('--reset')) {
    console.log('--reset: recreating the database (ALL data is deleted)...');
    execSync('npx prisma migrate reset --force', { stdio: 'inherit' });
  }
  const app = await NestFactory.createApplicationContext(AppModule, {
    logger: ['error', 'warn'],
  });
  try {
    if (await demoDataExists(app)) {
      if (process.argv.includes('--if-missing')) {
        console.log('Demo data already present, nothing to do.');
        return;
      }
      console.error(
        'Demo data already present. Run `npm run seed:demo -- --reset` to recreate the database.',
      );
      process.exitCode = 1;
      return;
    }
    const summary = await runDemoSeed(app);
    await printReport(app, summary);
    console.log(
      `\nLogins: ${DEMO_VP_EMAIL} / ${DEMO_FM_EMAIL} — password "${DEMO_PASSWORD}" (demo only)`,
    );
  } finally {
    await app.close();
  }
}

if (require.main === module) {
  main().catch((err: unknown) => {
    const r = (err as { response?: unknown }).response;
    console.error(r ? JSON.stringify(r) : err);
    process.exitCode = 1;
  });
}
