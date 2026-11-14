import { Controller, Get, Injectable, Module, Query } from '@nestjs/common';
import { ExchangeDirection, Prisma } from '@prisma/client';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, Max, Min } from 'class-validator';
import { monthEnd } from '../budget/term';
import { Clock } from '../common/clock';
import { addDays, parseDateOnly, todayIn } from '../common/dates';
import { lastMonths } from '../dashboard/dashboard-summary';
import { inMonth } from '../exchange/list-filters';
import { NationalCommitteeModule } from '../national-committee/national-committee.module';
import { NationalCommitteeService } from '../national-committee/national-committee.service';
import { PrismaService } from '../prisma/prisma.service';
import { ReportsModule } from '../reports/reports.module';
import { PnlService } from '../reports/pnl.service';
import {
  averages,
  bestAndWorst,
  exchangeByCategory,
  topAccounts,
} from './statistics';

class StatisticsQueryDto {
  /** How many months, ending with this month. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(3)
  @Max(12)
  months: number = 6;
}

/**
 * Statistics (VP request, 2026-11-13). Read-only: P&L figures come from PnlService, exchange
 * money from the payments (never posted amounts due), the National Committee from its service.
 */
@Injectable()
export class StatisticsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly pnl: PnlService,
    private readonly nc: NationalCommitteeService,
    private readonly clock: Clock,
  ) {}

  async get(q: StatisticsQueryDto) {
    const today = todayIn(this.clock.now());
    const months = lastMonths(today, q.months);
    const from = `${months[0]}-01`;

    const [reports, period, participants, ncYear] = await Promise.all([
      Promise.all(
        months.map((month) => this.pnl.report({ period: 'month', month })),
      ),
      // The same whole months as the bars, so the totals always equal their sum
      // (a record dated later this month is in both, never in one only).
      this.pnl.report({
        period: 'custom',
        dateFrom: from,
        dateTo: monthEnd(months[months.length - 1]),
      }),
      this.prisma.exchangeParticipant.findMany({
        where: {
          OR: [
            {
              direction: ExchangeDirection.OGX,
              dateApproved: { gte: parseDateOnly(addDays(from, -1)) },
            },
            {
              direction: ExchangeDirection.ICX,
              dateRealized: { gte: parseDateOnly(addDays(from, -1)) },
            },
          ],
        },
        select: {
          direction: true,
          category: true,
          fullName: true,
          dateApproved: true,
          dateRealized: true,
          collection: {
            select: {
              expectedAmount: true,
              payments: { select: { amount: true, reversedAt: true } },
            },
          },
        },
      }),
      this.nc.year(Number(today.slice(0, 4))),
    ]);

    const monthly = months.map((month, i) => {
      const inThisMonth = participants.filter((p) => inMonth(p, month));
      return {
        month,
        label: reports[i].range.label,
        income: reports[i].netRevenue,
        expenses: reports[i].totalExpenses,
        net: reports[i].net,
        apds: inThisMonth.filter((p) => p.direction === 'OGX').length,
        realizations: inThisMonth.filter((p) => p.direction === 'ICX').length,
      };
    });
    const inPeriod = participants.filter((p) =>
      months.some((m) => inMonth(p, m)),
    );
    const exchange = exchangeByCategory(
      inPeriod.map((p) => ({
        category: p.category,
        expected: p.collection?.expectedAmount ?? null,
        paid: (p.collection?.payments ?? [])
          .filter((x) => !x.reversedAt)
          .reduce((s, x) => s.plus(x.amount), new Prisma.Decimal(0)),
      })),
    );

    return {
      range: {
        from,
        to: monthEnd(months[months.length - 1]),
        months: q.months,
      },
      monthly,
      averages: averages(monthly),
      ...bestAndWorst(monthly),
      totals: {
        income: period.netRevenue,
        expenses: period.totalExpenses,
        net: period.net,
      },
      topIncome: topAccounts(period, 'income'),
      topExpenses: topAccounts(period, 'costs'),
      exchange,
      nationalCommittee: { year: ncYear.year, ...ncYear.totals },
    };
  }
}

@Controller('statistics')
export class StatisticsController {
  constructor(private readonly stats: StatisticsService) {}

  @Get()
  get(@Query() q: StatisticsQueryDto) {
    return this.stats.get(q);
  }
}

@Module({
  imports: [ReportsModule, NationalCommitteeModule],
  controllers: [StatisticsController],
  providers: [StatisticsService],
})
export class StatisticsModule {}
