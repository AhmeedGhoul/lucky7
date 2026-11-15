import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { ThrottlerModule } from '@nestjs/throttler';
import { ApprovalsModule } from './approvals/approvals.module';
import { AuditInterceptor } from './audit/audit.interceptor';
import { AttachmentsModule } from './attachments/attachments.module';
import { AuditModule } from './audit/audit.module';
import { AuthModule } from './auth/auth.module';
import { ApiThrottlerGuard } from './auth/guards/api-throttler.guard';
import { JwtAuthGuard } from './auth/guards/jwt-auth.guard';
import { RolesGuard } from './auth/guards/roles.guard';
import { ChartOfAccountsModule } from './chart-of-accounts/chart-of-accounts.module';
import { ClockModule } from './common/clock';
import { validateEnv } from './config/env.validation';
import { DashboardModule } from './dashboard/dashboard.module';
import { ExchangeModule } from './exchange/exchange.module';
import { HealthModule } from './health/health.module';
import { IdempotencyInterceptor } from './idempotency/idempotency.interceptor';
import { LedgerModule } from './ledger/ledger.module';
import { NationalCommitteeModule } from './national-committee/national-committee.module';
import { NotificationsModule } from './notifications/notifications.module';
import { PeopleModule } from './people/people.module';
import { PrismaModule } from './prisma/prisma.module';
import { ReportsModule } from './reports/reports.module';
import { StatisticsModule } from './statistics/statistics.module';
import { ExportsModule } from './exports/exports.module';
import { BudgetModule } from './budget/budget.module';
import { StorageModule } from './storage/storage.module';
import { SyncConflictsModule } from './sync-conflicts/sync-conflicts.module';
import { SemestersModule } from './semesters/semesters';
import { TodosModule } from './todos/todos.module';
import { TransactionsModule } from './transactions/transactions.module';
import { TreasuryModule } from './treasury/treasury.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, validate: validateEnv }), // loads + validates .env
    // Global rate limit per IP (H3). Routes may override it with @Throttle().
    ThrottlerModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => [
        {
          name: 'default',
          ttl: 60_000,
          limit: config.get<number>('THROTTLE_LIMIT', 300),
        },
      ],
    }),
    ClockModule,
    PrismaModule,
    AuditModule,
    ApprovalsModule,
    AuthModule,
    UsersModule,
    LedgerModule,
    TransactionsModule,
    ChartOfAccountsModule,
    TreasuryModule,
    PeopleModule,
    SemestersModule,
    ReportsModule,
    DashboardModule,
    ExchangeModule,
    NationalCommitteeModule,
    TodosModule,
    SyncConflictsModule,
    NotificationsModule,
    StatisticsModule,
    ExportsModule,
    BudgetModule,
    StorageModule,
    AttachmentsModule,
    HealthModule,
  ],
  providers: [
    // Order matters: rate limit first (cheap, stops floods before any DB work),
    // then authenticate (who are you?), then authorize (are you allowed?).
    { provide: APP_GUARD, useClass: ApiThrottlerGuard },
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
    // V29: answers a write sent again from its stored result. Before the audit interceptor
    // (interceptors run in this order), so a replay is never audited twice.
    { provide: APP_INTERCEPTOR, useClass: IdempotencyInterceptor },
    // Records every successful write in the audit log.
    { provide: APP_INTERCEPTOR, useClass: AuditInterceptor },
  ],
})
export class AppModule {}
