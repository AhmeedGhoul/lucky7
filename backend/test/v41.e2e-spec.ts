import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { JournalSourceType, PersonType, Role } from '@prisma/client';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { ExchangeSyncService } from '../src/exchange/exchange-sync.service';
import { GIS_CLIENT } from '../src/exchange/exchange.tokens';
import { GisApplication } from '../src/exchange/gis.types';
import { PrismaService } from '../src/prisma/prisma.service';
import { FakeGis, fixture } from './fake-gis';
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-11-25T10:00:00Z');
type Body = Record<string, unknown>;
type Page = {
  data: { allOpportunityApplication: { data: GisApplication[]; paging: Body } };
};

function page(apps: Partial<GisApplication>[]): Page {
  const f = structuredClone(fixture('ogx-page-1')) as unknown as Page;
  const template = f.data.allOpportunityApplication.data[0];
  f.data.allOpportunityApplication.data = apps.map((a) => ({
    ...template,
    ...a,
    person: { ...template.person, ...a.person },
  }));
  f.data.allOpportunityApplication.paging = { total_pages: 1 };
  return f;
}

/**
 * V41: an exchange payment of 0 is allowed and posts nothing; People hides exchange participants
 * that only came from GIS; a location statement can be read newest first.
 */
describe('V41 (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let vp: TestUser;
  const gis = new FakeGis();
  const http = () => request(app.getHttpServer());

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
    prisma = app.get(PrismaService);
    data = new TestData(app);
    vp = await data.user(Role.VP_FINANCE);
    gis.pages.ACCEPTED = [
      page([
        {
          id: '8101',
          person: { id: 'p-8101', full_name: 'Zero Payer' },
          current_status: 'matched',
          status: 'accepted',
          date_approved: null,
          date_matched: '2026-11-20T09:00:00Z',
        },
      ]),
    ];
    await app.get(ExchangeSyncService).refreshAccepted(null);
  });

  afterAll(async () => {
    await app.close();
  });

  it('records a payment of 0 without posting, and reverses it', async () => {
    const p = await prisma.exchangeParticipant.findUniqueOrThrow({
      where: { applicationId: '8101' },
    });
    await http()
      .patch(`/exchange/participants/${p.id}/collection`)
      .set(vp.auth)
      .send({ expectedAmount: '300', reason: 'Test fee' })
      .expect(200);
    const before = await prisma.journalEntry.count();
    const res = await http()
      .post(`/exchange/participants/${p.id}/payments`)
      .set(vp.auth)
      .send({ amount: '0', method: 'BANK_1' })
      .expect(201);
    const payments = (
      res.body as { collection: { payments: { id: string; amount: string }[] } }
    ).collection.payments;
    expect(payments.map((x) => x.amount)).toEqual(['0.000']);
    expect((res.body as Body).paid).toBe('0.000');
    // Nothing moved: no journal entry.
    expect(await prisma.journalEntry.count()).toBe(before);
    expect(
      await prisma.journalEntry.count({
        where: {
          sourceType: JournalSourceType.EXCHANGE_PAYMENT,
          sourceId: payments[0].id,
        },
      }),
    ).toBe(0);
    await http()
      .post(`/exchange/payments/${payments[0].id}/reverse`)
      .set(vp.auth)
      .send({ reason: 'Entered by mistake' })
      .expect(200);
    expect(await prisma.journalEntry.count()).toBe(before);
    // Negative amounts are still refused.
    await http()
      .post(`/exchange/participants/${p.id}/payments`)
      .set(vp.auth)
      .send({ amount: '-1', method: 'BANK_1' })
      .expect(400);
  });

  it('People hides participants that only came from GIS, keeps the ones used in the books', async () => {
    const names = async () =>
      (
        (
          await http()
            .get('/people')
            .query({ q: 'Zero Payer', pageSize: 50 })
            .set(vp.auth)
            .expect(200)
        ).body as { items: { fullName: string }[] }
      ).items.map((i) => i.fullName);
    const linked = await prisma.person.findFirstOrThrow({
      where: { gisPersonId: 'p-8101' },
    });
    expect(linked.type).toBe(PersonType.OTHER);
    expect(await names()).toEqual([]);
    // Used as the payer of a transaction: now it is one of "my" people.
    const acc = await data.accounts();
    await http()
      .post('/transactions')
      .set(vp.auth)
      .send({
        type: 'INCOME',
        amount: '10',
        accountId: acc['LC | Direct Revenue: oGV Program Fee'],
        payerId: linked.id,
        status: 'DRAFT',
      })
      .expect(201);
    expect(await names()).toEqual(['Zero Payer']);
  });

  it('a statement read newest first shows the same rows and balances, reversed', async () => {
    await data.fund(vp, 'BANK_2', '500');
    await data.fund(vp, 'BANK_2', '250');
    await data.fund(vp, 'BANK_2', '125');
    type St = {
      items: { change: string; balance: string }[];
      nextCursor: string | null;
      closingBalance: string;
    };
    const read = async (order: 'asc' | 'desc') => {
      const rows: St['items'] = [];
      let cursor: string | undefined;
      let closing = '';
      do {
        const st = (
          await http()
            .get('/treasury/locations/BANK_2/movements')
            .query({ order, limit: 2, ...(cursor ? { cursor } : {}) })
            .set(vp.auth)
            .expect(200)
        ).body as St;
        rows.push(...st.items);
        closing = st.closingBalance;
        cursor = st.nextCursor ?? undefined;
      } while (cursor);
      return { rows, closing };
    };
    const asc = await read('asc');
    const desc = await read('desc');
    expect(desc.rows).toEqual([...asc.rows].reverse());
    expect(desc.rows[0].balance).toBe(desc.closing);
  });
});
