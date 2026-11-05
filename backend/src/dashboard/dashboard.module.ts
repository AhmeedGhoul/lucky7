import { Controller, Get, Module } from '@nestjs/common';
import { ReportsModule } from '../reports/reports.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { DashboardService } from './dashboard.service';

/** Spec §14.1 dashboard (actuals). Both roles can read it. Read-only, so nothing is audited. */
@Controller('dashboard')
export class DashboardController {
  constructor(private readonly dashboard: DashboardService) {}

  @Get()
  summary() {
    return this.dashboard.summary();
  }
}

@Module({
  imports: [ReportsModule, TreasuryModule],
  controllers: [DashboardController],
  providers: [DashboardService],
})
export class DashboardModule {}
