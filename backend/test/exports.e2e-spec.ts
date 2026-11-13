import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { Role } from '@prisma/client';
import ExcelJS from 'exceljs';
import request from 'supertest';
import { App } from 'supertest/types';
import { AppModule } from '../src/app.module';
import { configureApp } from '../src/app.setup';
import { Clock } from '../src/common/clock';
import { PrismaService } from '../src/prisma/prisma.service';
import { TestData, TestUser } from './helpers';

const NOW = new Date('2026-12-31T10:00:00Z');
// A month no other suite posts in.
const FROM = '2023-07-01';
const TO = '2023-07-31';
const OFFICE = 'LC | Overhead Costs: (Office)';
const IGV_FEE = 'LC | Direct Revenue: iGV Partner Fee';

/** Data export: one Excel file, one sheet per section, for a period and filters. */
describe('Data export (e2e)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let data: TestData;
  let acc: Record<string, string>;
  let vp: TestUser;
  let viewer: TestUser;
  const http = () => request(app.getHttpServer());

  /** Downloads an export and opens it with exceljs. */
  async function download(query: string, user = vp) {
    const res = await http()
      .get(`/exports/xlsx?${query}`)
      .set(user.auth)
      .buffer(true)
      .parse((r, cb) => {
        const chunks: Buffer[] = [];
        r.on('data', (c: Buffer) => chunks.push(c));
        r.on('end', () => cb(null, Buffer.concat(chunks)));
      })
      .expect(200);
    expect(res.headers['content-type']).toContain('spreadsheetml');
    expect(res.headers['content-disposition']).toContain(
      `Lucky7-export-${FROM}-to-${TO}.xlsx`,
    );
    const wb = new ExcelJS.Workbook();
    const bytes = res.body as Buffer;
    await wb.xlsx.load(
      bytes.buffer.slice(
        bytes.byteOffset,
        bytes.byteOffset + bytes.length,
      ) as ArrayBuffer,
    );
    return wb;
  }

  /** Values of one column (by header text), below the header row. */
  function column(ws: ExcelJS.Worksheet, header: string): unknown[] {
    let headerRow = 0;
    let col = 0;
    ws.eachRow((row, n) => {
      if (headerRow) return;
      row.eachCell((cell, c) => {
        if (cell.value === header) {
          headerRow = n;
          col = c;
        }
      });
    });
    const out: unknown[] = [];
    for (let r = headerRow + 1; r <= ws.rowCount; r++)
      out.push(ws.getCell(r, col).value);
    return out;
  }

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(Clock)
      .useValue({ now: () => NOW })
      .compile();
    app = moduleRef.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    data = new TestData(app);
    acc = await data.accounts();
    vp = await data.user(Role.VP_FINANCE);
    viewer = await data.user(Role.VIEWER);
    await data.fund(vp, 'BANK_1');
    const payer = await data.other('Export Payer');
    for (const body of [
      {
        type: 'INCOME',
        amount: '250',
        accountId: acc[IGV_FEE],
        date: '2023-07-05',
        payerId: payer.id,
      },
      {
        type: 'EXPENSE',
        amount: '40.5',
        accountId: acc[OFFICE],
        date: '2023-07-06',
        payeeId: payer.id,
      },
    ])
      await http()
        .post('/transactions')
        .set(vp.auth)
        .send({ status: 'DONE', paymentSource: 'BANK_1', ...body })
        .expect(201);
    await http()
      .post('/transactions')
      .set(vp.auth)
      .send({
        type: 'EXPENSE',
        amount: '9',
        accountId: acc[OFFICE],
        date: '2023-07-07',
        status: 'DRAFT',
      })
      .expect(201);
  });

  afterAll(async () => {
    await app.close();
  });

  it("everything: a summary and one sheet per section, with the period's records", async () => {
    const wb = await download(`dateFrom=${FROM}&dateTo=${TO}`);
    expect(wb.worksheets.map((w) => w.name)).toEqual([
      'Summary',
      'Transactions',
      'Journal',
      'P&L',
      'Treasury',
      'People',
      'Exchange',
      'Exchange payments',
      'DM months',
      'DM payments',
      'To-Do',
      'Accounts',
    ]);
    const tx = wb.getWorksheet('Transactions')!;
    expect(column(tx, 'Status')).toEqual(['Done', 'Done', 'Draft']);
    expect(column(tx, 'Income (TND)')).toEqual([250, null, null]);
    expect(column(tx, 'Expense (TND)')).toEqual([null, 40.5, 9]);
    expect(column(tx, 'Account')).toEqual([IGV_FEE, OFFICE, OFFICE]);
    // The journal only has Done records, and it balances.
    const j = wb.getWorksheet('Journal')!;
    const sum = (v: unknown[]) =>
      v.reduce<number>((s, x) => s + (typeof x === 'number' ? x : 0), 0);
    expect(sum(column(j, 'Debit (TND)'))).toBeCloseTo(
      sum(column(j, 'Credit (TND)')),
      3,
    );
    expect(sum(column(j, 'Debit (TND)'))).toBeCloseTo(290.5, 3);
    // P&L result for the month.
    const pnl = wb.getWorksheet('P&L')!;
    const accounts = column(pnl, 'Account');
    const amounts = column(pnl, 'Amount (TND)');
    expect(amounts[accounts.indexOf('Net revenue')]).toBe(250);
    expect(amounts[accounts.indexOf('Total of all expenses')]).toBe(40.5);
    const summary = wb.getWorksheet('Summary')!;
    expect(column(summary, 'Value')).toContain(`${FROM} to ${TO}`);
  });

  it('filters and sections: only Expense rows, only the chosen sheets', async () => {
    const wb = await download(
      `dateFrom=${FROM}&dateTo=${TO}&sections=transactions,pnl&type=EXPENSE&status=DONE`,
    );
    expect(wb.worksheets.map((w) => w.name)).toEqual(['Transactions', 'P&L']);
    expect(column(wb.getWorksheet('Transactions')!, 'Expense (TND)')).toEqual([
      40.5,
    ]);
  });

  it('a viewer may export too; every export is in the audit log', async () => {
    const before = await prisma.auditLog.count({
      where: { action: 'data.exported' },
    });
    await download(`dateFrom=${FROM}&dateTo=${TO}&sections=accounts`, viewer);
    expect(
      await prisma.auditLog.count({ where: { action: 'data.exported' } }),
    ).toBe(before + 1);
  });

  it('clear refusals: dates the wrong way round, too long, unknown section, no login', async () => {
    await http()
      .get(`/exports/xlsx?dateFrom=${TO}&dateTo=${FROM}`)
      .set(vp.auth)
      .expect(400);
    await http()
      .get('/exports/xlsx?dateFrom=2020-01-01&dateTo=2026-12-31')
      .set(vp.auth)
      .expect(400);
    await http()
      .get(`/exports/xlsx?dateFrom=${FROM}&dateTo=${TO}&sections=secrets`)
      .set(vp.auth)
      .expect(400);
    await http().get(`/exports/xlsx?dateFrom=${FROM}&dateTo=${TO}`).expect(401);
  });
});
