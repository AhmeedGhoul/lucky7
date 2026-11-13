import {
  Controller,
  Get,
  Ip,
  Module,
  Query,
  StreamableFile,
} from '@nestjs/common';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { ReportsModule } from '../reports/reports.module';
import { ExportQueryDto } from './export.dto';
import { ExportService } from './export.service';

const XLSX =
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/** Data export as an Excel file (every role may read; each export is audited). */
@Controller('exports')
export class ExportsController {
  constructor(private readonly exports: ExportService) {}

  /** GET /exports/xlsx?dateFrom=2026-11-01&dateTo=2026-11-30&sections=transactions,pnl&… */
  @Get('xlsx')
  async xlsx(
    @Query() query: ExportQueryDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    const { buffer, fileName } = await this.exports.workbook(query, user, ip);
    return new StreamableFile(buffer, {
      type: XLSX,
      disposition: `attachment; filename="${fileName}"`,
      length: buffer.length,
    });
  }
}

@Module({
  imports: [ReportsModule],
  controllers: [ExportsController],
  providers: [ExportService],
})
export class ExportsModule {}
