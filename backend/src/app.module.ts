import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { AuditInterceptor } from './audit/audit.interceptor';
import { AuditModule } from './audit/audit.module';
import { AuthModule } from './auth/auth.module';
import { JwtAuthGuard } from './auth/guards/jwt-auth.guard';
import { RolesGuard } from './auth/guards/roles.guard';
import { ClockModule } from './common/clock';
import { validateEnv } from './config/env.validation';
import { HealthModule } from './health/health.module';
import { LedgerModule } from './ledger/ledger.module';
import { PeopleModule } from './people/people.module';
import { PrismaModule } from './prisma/prisma.module';
import { ReportsModule } from './reports/reports.module';
import { SemestersModule } from './semesters/semesters';
import { TransactionsModule } from './transactions/transactions.module';
import { TreasuryModule } from './treasury/treasury.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true, validate: validateEnv }), // loads + validates .env
    ClockModule,
    PrismaModule,
    AuditModule,
    AuthModule,
    UsersModule,
    LedgerModule,
    TransactionsModule,
    TreasuryModule,
    PeopleModule,
    SemestersModule,
    ReportsModule,
    HealthModule,
  ],
  providers: [
    // Order matters: authenticate first (who are you?), then authorize (are you allowed?).
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
    // Records every successful write in the audit log.
    { provide: APP_INTERCEPTOR, useClass: AuditInterceptor },
  ],
})
export class AppModule {}
