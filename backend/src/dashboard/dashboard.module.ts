import { Controller, Get, Module } from '@nestjs/common';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { BudgetModule } from '../budget/budget.module';
import { NationalCommitteeModule } from '../national-committee/national-committee.module';
import { TodosModule } from '../todos/todos.module';
import { ReportsModule } from '../reports/reports.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { DashboardService } from './dashboard.service';

/** Spec §14.1 dashboard (actuals). Both roles can read it. Read-only, so nothing is audited. */
@Controller('dashboard')
export class DashboardController {
  constructor(private readonly dashboard: DashboardService) {}

  @Get()
  summary(@CurrentUser() user: AuthUser) {
    return this.dashboard.summary(user);
  }
}

@Module({
  imports: [
    ReportsModule,
    TreasuryModule,
    NationalCommitteeModule,
    TodosModule,
    BudgetModule,
  ],
  controllers: [DashboardController],
  providers: [DashboardService],
})
export class DashboardModule {}
