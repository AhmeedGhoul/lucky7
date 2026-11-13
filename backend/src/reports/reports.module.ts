import {
  Controller,
  Get,
  Module,
  Param,
  ParseUUIDPipe,
  Query,
} from '@nestjs/common';
import { SemestersModule } from '../semesters/semesters';
import { PnlEntriesQueryDto, PnlQueryDto } from './dto/pnl-query.dto';
import { PnlService } from './pnl.service';

/** Reports (spec §14.2). Both roles prepare and read reports. Read-only. */
@Controller('reports')
export class ReportsController {
  constructor(private readonly pnl: PnlService) {}

  /** §9.1 P&L for a month, semester, year or custom range, grouped by the Chart of Accounts. */
  @Get('pnl')
  report(@Query() query: PnlQueryDto) {
    return this.pnl.report(query);
  }

  /** Drill-down from a whole section (REVENUE, DIRECT_COST, …): every account's lines in the period. */
  @Get('pnl/sections/:section/entries')
  sectionEntries(
    @Param('section') section: string,
    @Query() query: PnlEntriesQueryDto,
  ) {
    return this.pnl.sectionEntries(section, query);
  }

  /** Drill-down from one P&L account to the journal entries behind its amount. */
  @Get('pnl/accounts/:accountId/entries')
  entries(
    @Param('accountId', ParseUUIDPipe) accountId: string,
    @Query() query: PnlEntriesQueryDto,
  ) {
    return this.pnl.accountEntries(accountId, query);
  }
}

@Module({
  imports: [SemestersModule],
  controllers: [ReportsController],
  providers: [PnlService],
  exports: [PnlService],
})
export class ReportsModule {}
