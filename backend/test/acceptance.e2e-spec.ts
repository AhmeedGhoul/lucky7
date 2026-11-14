import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Prisma, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { ExchangeSyncService } from '../src/exchange/exchange-sync.service';
import { GIS_CLIENT } from '../src/exchange/exchange.tokens';
import { PrismaService } from '../src/prisma/prisma.service';
import { FakeGis, fixture } from './fake-gis';
import { TestData, TestUser } from './helpers';

/**
 * SPEC §18 — AUTHORITATIVE ACCEPTANCE TABLE, replayed row by row, in spec order.
 *
 * Every assertion goes through the public HTTP API, exactly as the mobile app would:
 *   P&L               GET /reports/pnl            (all-time custom range)
 *   Treasury          GET /treasury/balances
 *   Person balances   GET /people/:id/statement
 * Each row snapshots all three before and after, and asserts the exact change. Anything a
 * row does not mention must stay at 0.000 — that is how "once" and "unchanged" are proven.
 *
 * Rows whose module is not built yet are `it.todo` and name the module they wait for.
 * They turn into real tests when that module lands. Nothing here is faked.
 */

const NOW = new Date('2026-12-31T10:00:00Z');
const TODAY = '2026-12-31';
const OFFICE = 'LC | Overhead Costs: (Office)';
const IGTA_FEE = 'LC | Direct Revenue: iGTa Partner Fee';
const IGV_REFUNDS =
  'LC | Direct Revenue: iGV Refunds & Returns (contra account)';
const ALL_TIME = 'period=custom&dateFrom=2000-01-01&dateTo=2100-12-31';

type Body = Record<string, unknown>;
type Location = 'BANK_1' | 'BANK_2' | 'PETTY_CASH';

interface Snapshot {
  revenue: string; // net revenue
  contra: string;
  expenses: string; // total expenses
  loss: string; // Cash Shortage / Theft
  BANK_1: string;
  BANK_2: string;
  PETTY_CASH: string;
  held: string; // member-held LC funds of the tracked person
  advance: string; // advance outstanding of the tracked person
  owedByLc: string; // owed by the LC to the tracked person (personal expenses)
}
const ZERO: Snapshot = {
  revenue: '0.000',
  contra: '0.000',
  expenses: '0.000',
  loss: '0.000',
  BANK_1: '0.000',
  BANK_2: '0.000',
  PETTY_CASH: '0.000',
  held: '0.000',
  advance: '0.000',
  owedByLc: '0.000',
};

describe('Spec §18 acceptance table', () => {
  let app: INestApplication<App>;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let fm: TestUser;

  const http = () => request(app.getHttpServer());
  const post = (path: string, body: Body, user: TestUser = vp) =>
    http().post(path).set(user.auth).send(body);
  const postOk = async (
    path: string,
    body: Body,
    user: TestUser = vp,
    status = 201,
  ) => (await post(path, body, user).expect(status)).body as Body;
  const get = async <T = Body>(path: string, user: TestUser = vp) =>
    (await http().get(path).set(user.auth).expect(200)).body as T;

  /** P&L + treasury + (optionally) one person's balances, all read through the API. */
  async function snapshot(personId?: string): Promise<Snapshot> {
    const pnl = await get<{
      netRevenue: string;
      contraRevenue: { total: string };
      totalExpenses: string;
      costs: { LOSS: { total: string } };
    }>(`/reports/pnl?${ALL_TIME}`);
    const treasury = await get<{ locations: Record<Location, string> }>(
      '/treasury/balances',
    );
    let person = { held: '0.000', advance: '0.000', owedByLc: '0.000' };
    if (personId) {
      const s = await get<{
        memberHeldFunds: string;
        advancesOutstanding: string;
        owedByLc: { personalExpenses: string };
      }>(`/people/${personId}/statement`);
      person = {
        held: s.memberHeldFunds,
        advance: s.advancesOutstanding,
        owedByLc: s.owedByLc.personalExpenses,
      };
    }
    return {
      revenue: pnl.netRevenue,
      contra: pnl.contraRevenue.total,
      expenses: pnl.totalExpenses,
      loss: pnl.costs.LOSS.total,
      ...treasury.locations,
      ...person,
    };
  }

  /** Runs `action` and asserts exactly `expected` changed (everything else unchanged). */
  async function expectChange(
    action: () => Promise<unknown>,
    expected: Partial<Snapshot>,
    personId?: string,
  ) {
    const before = await snapshot(personId);
    await action();
    const after = await snapshot(personId);
    const delta = Object.fromEntries(
      (Object.keys(before) as (keyof Snapshot)[]).map((k) => [
        k,
        new Prisma.Decimal(after[k]).minus(before[k]).toFixed(3),
      ]),
    );
    expect(delta).toEqual({ ...ZERO, ...expected });
  }

  const person = async (type: 'LC_MEMBER' | 'OTHER', fullName: string) =>
    (await postOk('/people', { type, fullName })) as { id: string };

  // Recorded GIS responses for the exchange rows — never the real API.
  const gis = new FakeGis();

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .overrideProvider(GIS_CLIENT)
      .useValue(gis.client())
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    fm = await data.user(Role.FINANCE_MANAGER);
    // Money in each location (P&L-neutral loans), so spending rows aren't refused as overdrafts.
    for (const l of ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const)
      await data.fund(vp, l);
  });

  afterAll(async () => {
    await app.close();
  });

  // ── Transaction book ─────────────────────────────────────────────

  it('Create new transaction → Defaults to Draft, today’s date and logged-in responsible user', async () => {
    // Drafts are direct for a Finance Manager (V17 only gates money actions).
    const tx = await postOk(
      '/transactions',
      { type: 'EXPENSE', amount: '10', accountId: acc[OFFICE] },
      fm,
    );
    expect(tx).toMatchObject({
      status: 'DRAFT',
      date: TODAY,
      responsibleUser: { id: fm.id },
    });
  });

  it('VP changes responsible user → Allowed; change is audited', async () => {
    // Drafts are direct for a Finance Manager (V17 only gates money actions).
    const tx = await postOk(
      '/transactions',
      { type: 'EXPENSE', amount: '10', accountId: acc[OFFICE] },
      fm,
    );
    await http()
      .patch(`/transactions/${tx.id as string}`)
      .set(vp.auth)
      .send({ responsibleUserId: vp.id })
      .expect(200);
    const detail = await get<{
      responsibleUser: { id: string };
      auditHistory: { action: string; actor: { id: string } }[];
    }>(`/transactions/${tx.id as string}`);
    expect(detail.responsibleUser.id).toBe(vp.id);
    const change = detail.auditHistory.find(
      (a) => a.action === 'transaction.responsible_user_changed',
    );
    expect(change?.actor.id).toBe(vp.id);
  });

  it('Finance Manager changes responsible user → Rejected; responsible user remains logged-in user', async () => {
    // Drafts are direct for a Finance Manager (V17 only gates money actions).
    const tx = await postOk(
      '/transactions',
      { type: 'EXPENSE', amount: '10', accountId: acc[OFFICE] },
      fm,
    );
    await http()
      .patch(`/transactions/${tx.id as string}`)
      .set(fm.auth)
      .send({ responsibleUserId: vp.id })
      .expect(403);
    const detail = await get<{ responsibleUser: { id: string } }>(
      `/transactions/${tx.id as string}`,
    );
    expect(detail.responsibleUser.id).toBe(fm.id);
  });

  it('Income transaction → Shows payer and optional member receiver/holder; no expense payee field', async () => {
    const payer = await person('OTHER', 'Participant');
    const tx = await postOk('/transactions', {
      type: 'INCOME',
      amount: '1',
      accountId: acc[IGTA_FEE],
      payerId: payer.id,
    });
    expect(tx).toHaveProperty('payer.id', payer.id);
    expect(tx).toHaveProperty('receivedBy', null);
    expect(tx).not.toHaveProperty('payee');
    await post('/transactions', {
      type: 'INCOME',
      amount: '1',
      accountId: acc[IGTA_FEE],
      payeeId: payer.id,
    }).expect(400);
  });

  it('Expense transaction → Shows supplier/recipient and who paid; supports treasury or Personal Funds', async () => {
    const supplier = await person('OTHER', 'Supplier');
    const member = await person('LC_MEMBER', 'Payer member');
    const base = {
      type: 'EXPENSE',
      amount: '1',
      accountId: acc[OFFICE],
      payeeId: supplier.id,
      status: 'DONE',
    };
    const fromBank = await postOk('/transactions', {
      ...base,
      paymentSource: 'BANK_1',
    });
    const personal = await postOk('/transactions', {
      ...base,
      paymentSource: 'PERSONAL_FUNDS',
      paidByMemberId: member.id,
    });
    expect(fromBank).toMatchObject({
      payee: { id: supplier.id },
      paidBy: null,
    });
    expect(personal).toMatchObject({
      payee: { id: supplier.id },
      paidBy: { id: member.id },
    });
    expect(personal).not.toHaveProperty('payer');
  });

  it('Draft or Pending → No actual P&L, treasury or person balance effect', async () => {
    const m = await person('LC_MEMBER', 'Draft member');
    const payer = await person('OTHER', 'Draft payer');
    await expectChange(
      async () => {
        await postOk('/transactions', {
          type: 'INCOME',
          amount: '500',
          accountId: acc[IGTA_FEE],
          paymentSource: 'MEMBER_HELD',
          receivedByMemberId: m.id,
          payerId: payer.id,
        });
        await postOk('/transactions', {
          type: 'EXPENSE',
          amount: '400',
          accountId: acc[OFFICE],
          paymentSource: 'PERSONAL_FUNDS',
          paidByMemberId: m.id,
          status: 'PENDING',
        });
      },
      {},
      m.id,
    );
  });

  it.todo(
    'Pending reminder → Does not enter cash-flow forecast automatically  [dropped by VP decision V16: no forecast]',
  );

  // Rows 8–12 send paymentMethod (Bank 1 / Bank 2 / Cash + optional member), as the app does
  // since VP decision V1. The server derives the PaymentSource; the ledger rules are unchanged.
  it('Done income directly to Bank 1 → Revenue increases once; Bank 1 increases once', async () => {
    const payer = await person('OTHER', 'Payer');
    let id = '';
    await expectChange(
      async () => {
        const tx = await postOk('/transactions', {
          type: 'INCOME',
          amount: '150',
          accountId: acc[IGTA_FEE],
          paymentMethod: 'BANK_1',
          payerId: payer.id,
          status: 'DONE',
        });
        id = tx.id as string;
        await http()
          .patch(`/transactions/${id}`)
          .set(vp.auth)
          .send({ status: 'DONE' })
          .expect(409); // not twice
      },
      { revenue: '150.000', BANK_1: '150.000' },
    );
  });

  it('Done expense from Bank 2 → Expense increases once; Bank 2 decreases once', async () => {
    const supplier = await person('OTHER', 'Supplier B2');
    await expectChange(
      () =>
        postOk('/transactions', {
          type: 'EXPENSE',
          amount: '100',
          accountId: acc[OFFICE],
          paymentMethod: 'BANK_2',
          payeeId: supplier.id,
          status: 'DONE',
        }),
      { expenses: '100.000', BANK_2: '-100.000' },
    );
  });

  it('Done expense from Petty Cash → Expense increases once; Petty Cash decreases once', async () => {
    const supplier = await person('OTHER', 'Supplier PC');
    await expectChange(
      () =>
        postOk('/transactions', {
          type: 'EXPENSE',
          amount: '35.500',
          accountId: acc[OFFICE],
          paymentMethod: 'CASH',
          payeeId: supplier.id,
          status: 'DONE',
        }),
      { expenses: '35.500', PETTY_CASH: '-35.500' },
    );
  });

  // ── Members, treasury ────────────────────────────────────────────

  let sara: { id: string };
  let saraExpenseId = '';

  it('Member pays LC expense personally → P&L expense increases; LC treasury unchanged; amount owed to member increases', async () => {
    sara = await person('LC_MEMBER', 'Sara');
    const supplier = await person('OTHER', 'Office supplier');
    await expectChange(
      async () => {
        const tx = await postOk('/transactions', {
          type: 'EXPENSE',
          amount: '100',
          accountId: acc[OFFICE],
          paymentMethod: 'CASH', // + member -> PERSONAL_FUNDS (A14)
          paidByMemberId: sara.id,
          payeeId: supplier.id,
          status: 'DONE',
        });
        saraExpenseId = tx.id as string;
        expect(tx.paymentSource).toBe('PERSONAL_FUNDS');
      },
      { expenses: '100.000', owedByLc: '100.000' },
      sara.id,
    );
  });

  it('Reimburse member → Selected treasury decreases; amount owed to member decreases; P&L unchanged', async () => {
    await expectChange(
      () =>
        postOk('/treasury/reimbursements', {
          memberId: sara.id,
          fromLocation: 'BANK_1',
          expenses: [{ transactionId: saraExpenseId }],
        }),
      { BANK_1: '-100.000', owedByLc: '-100.000' },
      sara.id,
    );
  });

  let ali: { id: string };

  it('Member collects LC income → P&L income increases; member-held LC funds increase; treasury unchanged', async () => {
    ali = await person('LC_MEMBER', 'Ali');
    const payer = await person('OTHER', 'Participant payer');
    await expectChange(
      () =>
        postOk('/transactions', {
          type: 'INCOME',
          amount: '150',
          accountId: acc[IGTA_FEE],
          paymentMethod: 'CASH', // + member -> MEMBER_HELD
          receivedByMemberId: ali.id,
          payerId: payer.id,
          status: 'DONE',
        }),
      { revenue: '150.000', held: '150.000' },
      ali.id,
    );
  });

  it('Member hands over collected money → Member-held balance decreases; selected treasury increases; P&L unchanged', async () => {
    await expectChange(
      () =>
        postOk('/treasury/handovers', {
          memberId: ali.id,
          toLocation: 'PETTY_CASH',
          amount: '150',
        }),
      { held: '-150.000', PETTY_CASH: '150.000' },
      ali.id,
    );
  });

  it('Transfer Bank 1 to Bank 2 → Bank 1 decreases and Bank 2 increases; P&L unchanged', async () => {
    await expectChange(
      () =>
        postOk('/treasury/transfers', {
          fromLocation: 'BANK_1',
          toLocation: 'BANK_2',
          amount: '200',
        }),
      { BANK_1: '-200.000', BANK_2: '200.000' },
    );
  });

  it('Transfer bank to petty cash → Bank decreases and Petty Cash increases; P&L unchanged', async () => {
    await expectChange(
      () =>
        postOk('/treasury/transfers', {
          fromLocation: 'BANK_2',
          toLocation: 'PETTY_CASH',
          amount: '60',
        }),
      { BANK_2: '-60.000', PETTY_CASH: '60.000' },
    );
  });

  // UI hidden by VP decision V3; ledger behaviour still guaranteed.
  it('Advance to member → Member-held advance increases; no expense until actual spending is recorded', async () => {
    const m = await person('LC_MEMBER', 'Advance member');
    const supplier = await person('OTHER', 'Advance supplier');
    await expectChange(
      () =>
        postOk('/treasury/advances', {
          memberId: m.id,
          fromLocation: 'PETTY_CASH',
          amount: '200',
        }),
      { advance: '200.000', PETTY_CASH: '-200.000' }, // no expense
      m.id,
    );
    // Only when actual spending is recorded does the expense appear.
    await expectChange(
      () =>
        postOk('/transactions', {
          type: 'EXPENSE',
          amount: '120',
          accountId: acc[OFFICE],
          paymentSource: 'MEMBER_ADVANCE',
          paidByMemberId: m.id,
          payeeId: supplier.id,
          status: 'DONE',
        }),
      { expenses: '120.000', advance: '-120.000' },
      m.id,
    );
  });

  // UI hidden by VP decision V2; ledger behaviour still guaranteed.
  it('Cash shortage 500 book / 450 counted → 50 TND loss appears under Cash Shortage / Theft and Petty Cash decreases by 50', async () => {
    // Bring Petty Cash to exactly 500 with P&L-neutral moves.
    const petty = new Prisma.Decimal(
      (await get<{ locations: Record<Location, string> }>('/treasury/balances'))
        .locations.PETTY_CASH,
    );
    const diff = new Prisma.Decimal(500).minus(petty);
    if (diff.isPositive()) await data.fund(vp, 'PETTY_CASH', diff.toFixed(3));
    if (diff.isNegative()) {
      await postOk('/treasury/transfers', {
        fromLocation: 'PETTY_CASH',
        toLocation: 'BANK_1',
        amount: diff.abs().toFixed(3),
      });
    }

    let recId = '';
    await expectChange(async () => {
      const rec = await postOk('/treasury/reconciliations', {
        location: 'PETTY_CASH',
        countedBalance: '450',
      });
      expect(rec).toMatchObject({
        expectedBalance: '500.000',
        difference: '-50.000',
        status: 'UNDER_INVESTIGATION',
      });
      recId = rec.id as string;
    }, {}); // nothing is posted until the VP confirms

    await expectChange(
      () =>
        postOk(
          `/treasury/reconciliations/${recId}/confirm-shortage`,
          { resolution: 'Confirmed missing' },
          vp,
          200,
        ),
      { expenses: '50.000', loss: '50.000', PETTY_CASH: '-50.000' },
    );
    const pnl = await get<{ costs: { LOSS: { groups: { name: string }[] } } }>(
      `/reports/pnl?${ALL_TIME}`,
    );
    expect(pnl.costs.LOSS.groups.map((g) => g.name)).toContain(
      'LC | Cash Shortage / Theft',
    );
  });

  // ── Exchange collections ─────────────────────────────────────────

  type GisRow = Record<string, unknown> & {
    opportunity: Record<string, unknown>;
  };
  /** One GIS page with the given rows, built from the recorded fixture shape. */
  function gisPage(base: string, rows: Partial<GisRow>[]) {
    const f = structuredClone(fixture(base)) as {
      data: { allOpportunityApplication: { data: GisRow[] } };
    };
    const template = f.data.allOpportunityApplication.data[0];
    f.data.allOpportunityApplication.data = rows.map((r) => ({
      ...template,
      ...r,
    }));
    return f;
  }
  const opportunity = (programme: string, duration: string) => ({
    title: 'Acceptance opportunity',
    id: '1',
    programme: { short_name_display: programme },
    opportunity_duration_type: { duration_type: duration },
  });
  const syncStream = (stream: 'OGX' | 'ICX') =>
    app.get(ExchangeSyncService).runStream(stream, 'CRON');
  const exchangeRecord = (applicationId: string) =>
    app.get(PrismaService).exchangeParticipant.findUniqueOrThrow({
      where: { applicationId },
      include: { collection: { include: { payments: true } } },
    });

  it('API records outgoing APD → Create one amount-due record; no payment or P&L income assumed', async () => {
    gis.pages.OGX = [
      gisPage('ogx-page-1', [
        { id: 'acc-ogx-1', opportunity: opportunity('GV', 'short') },
      ]),
    ];
    const entries = await app.get(PrismaService).journalEntry.count();
    // Synced twice: the second run must not create a second record.
    await expectChange(async () => {
      expect((await syncStream('OGX')).status).toBe('SUCCESS');
      expect((await syncStream('OGX')).status).toBe('SUCCESS');
    }, {});
    expect(await app.get(PrismaService).journalEntry.count()).toBe(entries);
    const p = await exchangeRecord('acc-ogx-1');
    expect(p.category).toBe('OGV');
    expect(p.collection).not.toBeNull();
    expect(p.collection?.payments).toEqual([]);
    expect(
      await app
        .get(PrismaService)
        .exchangeCollection.count({ where: { participantId: p.id } }),
    ).toBe(1);
  });

  it('API records incoming realization → Create one amount-due record; no payment or P&L income assumed', async () => {
    gis.pages.ICX = [
      gisPage('icx-page-1', [
        { id: 'acc-icx-1', opportunity: opportunity('GTa', 'mid') },
      ]),
    ];
    const entries = await app.get(PrismaService).journalEntry.count();
    await expectChange(async () => {
      expect((await syncStream('ICX')).status).toBe('SUCCESS');
      expect((await syncStream('ICX')).status).toBe('SUCCESS');
    }, {});
    expect(await app.get(PrismaService).journalEntry.count()).toBe(entries);
    const p = await exchangeRecord('acc-icx-1');
    expect(p.category).toBe('IGTA');
    // iGTa mid = 280 since VP decision V8 (spec §7.2 said 320).
    expect(p.collection?.expectedAmount?.toFixed(3)).toBe('280.000');
    expect(p.collection?.payments).toEqual([]);
    const detail = await get<Body>(`/exchange/participants/${p.id}`);
    expect(detail).toMatchObject({ paid: '0.000', status: 'UNPAID' });
  });

  // Spec row: Short 250, Mid 320, Long 350. Amounts changed by VP decision V8 (2026-11-13):
  // Short 250, Mid 280, Long 320. The row's rule (a fixed fee by duration) is unchanged.
  it('Incoming iGTa/iGTe fee → Short 250, Mid 320, Long 350 TND [amounts per VP decision V8: 250 / 280 / 320]', async () => {
    const cases = [
      ['GTa', 'short', '250.000'],
      ['GTa', 'mid', '280.000'],
      ['GTa', 'long', '320.000'],
      ['GTe', 'short', '250.000'],
      ['GTe', 'mid', '280.000'],
      ['GTe', 'long', '320.000'],
    ] as const;
    gis.pages.ICX = [
      gisPage(
        'icx-page-1',
        cases.map(([programme, duration]) => ({
          id: `acc-fee-${programme}-${duration}`,
          opportunity: opportunity(programme, duration),
        })),
      ),
    ];
    await expectChange(async () => {
      expect((await syncStream('ICX')).status).toBe('SUCCESS');
    }, {});
    for (const [programme, duration, amount] of cases) {
      const p = await exchangeRecord(`acc-fee-${programme}-${duration}`);
      expect(p.collection?.expectedAmount?.toFixed(3)).toBe(amount);
    }
  });

  // ── National Committee ───────────────────────────────────────────

  /** Synced participants in one month (GIS data), counted by the National Committee calculator. */
  async function ncParticipants(
    month: string,
    rows: [category: string, duration: string | null][],
  ) {
    for (const [category, duration] of rows) {
      const outgoing = category.startsWith('O');
      const at = new Date(`${month}-10T10:00:00Z`);
      await app.get(PrismaService).exchangeParticipant.create({
        data: {
          applicationId: `acc-nc-${month}-${Math.random().toString(36).slice(2)}`,
          gisPersonId: 'nc',
          fullName: `NC ${category}`,
          direction: outgoing ? 'OGX' : 'ICX',
          category: category as 'OGV',
          duration: duration as 'SHORT' | null,
          gisStatus: outgoing ? 'approved' : 'realized',
          dateApproved: outgoing ? at : null,
          dateRealized: outgoing ? null : at,
          raw: {},
          lastSeenAt: NOW,
        },
      });
    }
  }
  const ncLines = async (month: string) =>
    (
      (await postOk(`/national-committee/${month}/calculate`, {}, vp, 200)) as {
        lines: {
          component: string;
          duration: string | null;
          count: number;
          rate: string;
          amount: string;
        }[];
      }
    ).lines.map(
      (l) =>
        `${l.component}${l.duration ? ` ${l.duration}` : ''} ${l.count}×${l.rate}`,
    );

  it('National Committee iGTa/iGTe realization → 35 TND per realization; never 250/320/350', async () => {
    await ncParticipants('2026-01', [
      ['IGTA', 'SHORT'],
      ['IGTA', 'LONG'],
      ['IGTE', 'MID'],
    ]);
    expect(await ncLines('2026-01')).toEqual([
      'FIXED 1×798.180',
      'IGTA 2×35.000',
      'IGTE 1×35.000',
    ]);
  });

  it('National Committee iGV realization → 50 TND per realization', async () => {
    await ncParticipants('2026-02', [
      ['IGV', null],
      ['IGV', null],
      ['IGV', null],
    ]);
    expect(await ncLines('2026-02')).toEqual([
      'FIXED 1×798.180',
      'IGV 3×50.000',
    ]);
  });

  it('National Committee outgoing APD → oGV 67; oGTa/oGTe Short 80, Mid 90, Long 100 TND', async () => {
    await ncParticipants('2026-03', [
      ['OGV', 'SHORT'],
      ['OGTA', 'SHORT'],
      ['OGTA', 'MID'],
      ['OGTA', 'LONG'],
      ['OGTE', 'SHORT'],
      ['OGTE', 'MID'],
      ['OGTE', 'LONG'],
    ]);
    expect(await ncLines('2026-03')).toEqual([
      'FIXED 1×798.180',
      'OGV 1×67.000',
      'OGTA SHORT 1×80.000',
      'OGTA MID 1×90.000',
      'OGTA LONG 1×100.000',
      'OGTE SHORT 1×80.000',
      'OGTE MID 1×90.000',
      'OGTE LONG 1×100.000',
    ]);
  });

  it('National Committee fixed amount → 798.18 TND per applicable month, generated once', async () => {
    expect(await ncLines('2026-04')).toEqual(['FIXED 1×798.180']);
    expect(await ncLines('2026-04')).toEqual(['FIXED 1×798.180']);
    const payables = await app.get(PrismaService).ncPayable.findMany({
      where: { month: new Date('2026-04-01') },
      include: { lines: true },
    });
    expect(payables).toHaveLength(1);
    expect(payables[0].lines).toHaveLength(1);
  });

  it('Calculate but do not pay NC amount → Payable is visible; no actual P&L expense or treasury reduction', async () => {
    await ncParticipants('2026-05', [['OGV', null]]);
    await expectChange(() => ncLines('2026-05'), {});
    expect(await get('/national-committee/2026-05')).toMatchObject({
      calculated: true,
      total: '865.180',
      outstanding: '865.180',
      status: 'UNPAID',
    });
  });

  it('Pay NC amount → Expense recognized once; selected treasury balance decreases once', async () => {
    await expectChange(
      () =>
        postOk('/national-committee/2026-05/payments', {
          amount: '865.180',
          location: 'BANK_2',
        }),
      { expenses: '865.180', BANK_2: '-865.180' },
    );
    expect(await get('/national-committee/2026-05')).toMatchObject({
      status: 'PAID',
      outstanding: '0.000',
    });
  });

  // ── Exchange payments ────────────────────────────────────────────

  /** An incoming iGTa short participant (amount due 250.000), synced from the fake GIS. */
  async function payableParticipant(applicationId: string) {
    gis.pages.ICX = [
      gisPage('icx-page-1', [
        { id: applicationId, opportunity: opportunity('GTa', 'short') },
      ]),
    ];
    expect((await syncStream('ICX')).status).toBe('SUCCESS');
    return exchangeRecord(applicationId);
  }

  it('Participant pays member → Participant income recognized once; member-held funds increase, not bank/cash', async () => {
    const p = await payableParticipant('acc-pay-member');
    const sami = await person('LC_MEMBER', 'Sami (exchange cash)');
    await expectChange(
      () =>
        postOk(`/exchange/participants/${p.id}/payments`, {
          amount: '250',
          method: 'CASH',
          collectedByMemberId: sami.id,
        }),
      { revenue: '250.000', held: '250.000' },
      sami.id,
    );
    const detail = await get<Body>(`/exchange/participants/${p.id}`);
    expect(detail).toMatchObject({
      paid: '250.000',
      outstanding: '0.000',
      status: 'PAID',
    });
  });

  it('Participant payment handover → Member-held balance decreases and selected treasury increases; no second income', async () => {
    const p = await payableParticipant('acc-pay-handover');
    const lina = await person('LC_MEMBER', 'Lina (exchange cash)');
    await postOk(`/exchange/participants/${p.id}/payments`, {
      amount: '250',
      method: 'CASH',
      collectedByMemberId: lina.id,
    });
    await expectChange(
      () =>
        postOk('/treasury/handovers', {
          memberId: lina.id,
          toLocation: 'BANK_1',
          amount: '250',
        }),
      { held: '-250.000', BANK_1: '250.000' },
      lina.id,
    );
  });

  // ── Planning ─────────────────────────────────────────────────────

  it('Semester budget → One semester budget by account; only revenue/expense accounts budgeted', async () => {
    const entries = await app.get(PrismaService).journalEntry.count();
    const save = (
      lines: { accountId: string; month: string; amount: string }[],
      semester: object,
    ) =>
      http()
        .post('/budgets')
        .set(vp.auth)
        .send({ ...semester, lines });
    const first = await save(
      [
        {
          accountId: acc['LC | Direct Revenue: iGV Partner Fee'],
          month: '2018-02',
          amount: '1000',
        },
        { accountId: acc['LC | Bank Fees'], month: '2018-03', amount: '50' },
      ],
      {
        newSemester: {
          label: 'Semester 1 2018.19',
          startDate: '2018-02-01',
          endDate: '2018-08-31',
        },
      },
    ).expect(201);
    const semesterId = (first.body as { semester: { id: string } }).semester.id;
    // Saving again replaces it: still one budget for the semester.
    await save(
      [{ accountId: acc['LC | Bank Fees'], month: '2018-03', amount: '60' }],
      { semesterId },
    ).expect(201);
    expect(
      await app.get(PrismaService).budget.count({ where: { semesterId } }),
    ).toBe(1);
    // Bank and cash accounts (and other control accounts) are never budget lines.
    await save([{ accountId: acc.BANK_1, month: '2018-03', amount: '1' }], {
      semesterId,
    }).expect(400);
    // A budget is a plan: it never posts.
    expect(await app.get(PrismaService).journalEntry.count()).toBe(entries);
  });
  it.todo(
    'Event scenario → Three delegation scenarios each calculate revenue, costs and projected P&L; no actual posting  [dropped by VP decision V16]',
  );
  it('Complete To-Do item → Task status changes; no automatic transaction or P&L posting', async () => {
    const todo = await postOk('/todos', {
      title: 'Buy a whiteboard',
      expectedAmount: '120',
      suggestedAccountId: acc[OFFICE],
    });
    const entries = await app.get(PrismaService).journalEntry.count();
    await expectChange(async () => {
      const res = await http()
        .patch(`/todos/${String(todo.id)}`)
        .set(vp.auth)
        .send({ status: 'DONE' })
        .expect(200);
      expect(res.body).toMatchObject({ status: 'DONE' });
    }, {});
    expect(await app.get(PrismaService).journalEntry.count()).toBe(entries);
  });

  // ── Reports ──────────────────────────────────────────────────────

  it('P&L report → Includes actual received income and actual paid expenses/losses; excludes reminders, unpaid obligations and internal transfers', async () => {
    const payer = await person('OTHER', 'P&L payer');
    const supplier = await person('OTHER', 'P&L supplier');
    const refunded = await person('OTHER', 'P&L refunded');
    const done = { status: 'DONE', paymentSource: 'BANK_1' };

    await expectChange(
      async () => {
        // Counted: actual income, an actual refund (contra), an actual expense.
        await postOk('/transactions', {
          ...done,
          type: 'INCOME',
          amount: '300',
          accountId: acc[IGTA_FEE],
          payerId: payer.id,
        });
        await postOk('/transactions', {
          ...done,
          type: 'INCOME',
          amount: '20',
          accountId: acc[IGV_REFUNDS],
          payerId: refunded.id,
        });
        await postOk('/transactions', {
          ...done,
          type: 'EXPENSE',
          amount: '80',
          accountId: acc[OFFICE],
          payeeId: supplier.id,
        });
        // Excluded: a Draft, a Pending reminder, an internal transfer, a loan, and a reversed expense.
        await postOk('/transactions', {
          type: 'INCOME',
          amount: '9000',
          accountId: acc[IGTA_FEE],
        });
        await postOk('/transactions', {
          type: 'EXPENSE',
          amount: '8000',
          accountId: acc[OFFICE],
          status: 'PENDING',
        });
        await postOk('/treasury/transfers', {
          fromLocation: 'BANK_2',
          toLocation: 'BANK_1',
          amount: '70',
        });
        await data.fund(vp, 'BANK_2', '500');
        const wrong = await postOk('/transactions', {
          ...done,
          type: 'EXPENSE',
          amount: '45',
          accountId: acc[OFFICE],
          payeeId: supplier.id,
        });
        await postOk(
          `/transactions/${wrong.id as string}/reverse`,
          { reason: 'Entered by mistake' },
          vp,
          200,
        );
      },
      {
        revenue: '280.000', // 300 income − 20 refund
        contra: '20.000', // shown separately
        expenses: '80.000', // the reversed 45 nets to zero
        BANK_1: '270.000', // +300 −20 −80 +70 (−45 +45)
        BANK_2: '430.000', // −70 +500 (loan)
      },
    );

    const report = await get<Body>(`/reports/pnl?${ALL_TIME}`);
    expect(JSON.stringify(report)).not.toMatch(
      /Bank Account|Petty Cash|Internal \|/,
    );
  });
});
