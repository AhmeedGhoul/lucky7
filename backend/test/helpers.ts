import { INestApplication } from '@nestjs/common';
import { PersonType, Prisma, Role } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { App } from 'supertest/types';
import { PasswordService } from '../src/auth/password.service';
import { PrismaService } from '../src/prisma/prisma.service';
import { PnlService } from '../src/reports/pnl.service';

export const TEST_PASSWORD = 'a-long-test-password';

export interface TestUser {
  id: string;
  email: string;
  role: Role;
  token: string;
  refreshToken: string;
  auth: { Authorization: string };
}

/** Small helpers shared by e2e tests: create users/people directly in the DB and log in over HTTP. */
export class TestData {
  private passwordHash?: string;

  constructor(private readonly app: INestApplication<App>) {}

  get prisma(): PrismaService {
    return this.app.get(PrismaService);
  }

  async user(role: Role): Promise<TestUser> {
    this.passwordHash ??= await this.app
      .get(PasswordService)
      .hash(TEST_PASSWORD);
    const email = `${role.toLowerCase()}-${randomUUID()}@test.org`;
    const user = await this.prisma.user.create({
      data: {
        email,
        fullName: `Test ${role}`,
        role,
        passwordHash: this.passwordHash,
      },
    });
    const res = await request(this.app.getHttpServer())
      .post('/auth/login')
      .send({ email, password: TEST_PASSWORD })
      .expect(200);
    const { accessToken: token, refreshToken } = res.body as {
      accessToken: string;
      refreshToken: string;
    };
    return {
      id: user.id,
      email,
      role,
      token,
      refreshToken,
      auth: { Authorization: `Bearer ${token}` },
    };
  }

  member(fullName = `Member ${randomUUID().slice(0, 8)}`) {
    return this.prisma.person.create({
      data: { type: PersonType.LC_MEMBER, fullName },
    });
  }

  other(fullName = `Supplier ${randomUUID().slice(0, 8)}`) {
    return this.prisma.person.create({
      data: { type: PersonType.OTHER, fullName },
    });
  }

  /** Chart of Accounts ids by systemKey or by full name. */
  async accounts(): Promise<Record<string, string>> {
    const rows = await this.prisma.chartOfAccount.findMany();
    return Object.fromEntries(rows.map((a) => [a.systemKey ?? a.name, a.id]));
  }

  /**
   * Puts money into a location with a LOAN deposit (repeatable and P&L-neutral),
   * so tests can spend from Bank 1 / Bank 2 / Petty Cash without hitting the overdraft guard.
   */
  async fund(
    user: TestUser,
    location: 'BANK_1' | 'BANK_2' | 'PETTY_CASH',
    amount = '1000000',
  ): Promise<void> {
    const lender = await this.other('Test lender');
    // Petty Cash can't receive a deposit (VP decision V4): fund Bank 1, then transfer the cash.
    const via = location === 'PETTY_CASH' ? 'BANK_1' : location;
    await request(this.app.getHttpServer())
      .post('/treasury/deposits')
      .set(user.auth)
      .send({ location: via, amount, nature: 'LOAN', lenderId: lender.id })
      .expect(201);
    if (via !== location) {
      await request(this.app.getHttpServer())
        .post('/treasury/transfers')
        .set(user.auth)
        .send({ fromLocation: via, toLocation: location, amount })
        .expect(201);
    }
  }
}

/** P&L totals as Decimals, from the production PnlService (the single P&L implementation). */
export interface PnlTotals {
  grossRevenue: Prisma.Decimal;
  netRevenue: Prisma.Decimal;
  expenses: Prisma.Decimal;
  net: Prisma.Decimal;
}

/** Inclusive date range; defaults to "all time". */
export async function pnlTotals(
  app: INestApplication,
  dateFrom = '1900-01-01',
  dateTo = '9999-12-31',
): Promise<PnlTotals> {
  const r = await app
    .get(PnlService)
    .report({ period: 'custom', dateFrom, dateTo });
  return {
    grossRevenue: new Prisma.Decimal(r.revenue.total),
    netRevenue: new Prisma.Decimal(r.netRevenue),
    expenses: new Prisma.Decimal(r.totalExpenses),
    net: new Prisma.Decimal(r.net),
  };
}
