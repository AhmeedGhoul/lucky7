import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Module,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { SemestersModule } from '../semesters/semesters';
import {
  BudgetHistoryQueryDto,
  BudgetPreviewQueryDto,
  BudgetReportQueryDto,
  EditBudgetLineDto,
  SaveBudgetDto,
} from './budget.dto';
import { BudgetService, type BudgetUpload } from './budget.service';

/** A budget file is small: 5 MB is plenty for a few hundred rows. */
const upload = FileInterceptor('file', {
  limits: { fileSize: 5 * 1024 * 1024, files: 1, fields: 0, parts: 2 },
});

/**
 * Semester budget (spec §10, V25). Every role reads; both finance roles import and edit (a
 * budget is not money, so a Finance Manager needs no approval). Viewers are refused by RolesGuard.
 */
@Controller('budgets')
@AuditedInService()
export class BudgetController {
  constructor(private readonly budgets: BudgetService) {}

  /** Semesters, each with whether it has a budget. */
  @Get()
  list() {
    return this.budgets.list();
  }

  /** The current semester's budget vs actual, or null. */
  @Get('current')
  current() {
    return this.budgets.current();
  }

  /** Reads an Excel or PDF budget and shows what it contains. Saves nothing. */
  @Post('preview')
  @HttpCode(HttpStatus.OK)
  @UseInterceptors(upload)
  preview(
    @UploadedFile() file: BudgetUpload | undefined,
    @Query() q: BudgetPreviewQueryDto,
  ) {
    return this.budgets.preview(file, q.term, q.semester);
  }

  /** Saves a whole budget for a semester (replacing the previous one, kept in the history). */
  @Post()
  save(
    @Body() dto: SaveBudgetDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.budgets.save(dto, { user, ip });
  }

  /** The whole semester, or one month of it with ?month=YYYY-MM. */
  @Get(':semesterId')
  report(
    @Param('semesterId', ParseUUIDPipe) semesterId: string,
    @Query() q: BudgetReportQueryDto,
  ) {
    return this.budgets.report(semesterId, q.month);
  }

  /** Changes one planned amount; the old value is kept in the history. */
  @Patch(':semesterId/lines')
  edit(
    @Param('semesterId', ParseUUIDPipe) semesterId: string,
    @Body() dto: EditBudgetLineDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.budgets.editLine(semesterId, dto, { user, ip });
  }

  @Get(':semesterId/history')
  history(
    @Param('semesterId', ParseUUIDPipe) semesterId: string,
    @Query() q: BudgetHistoryQueryDto,
  ) {
    return this.budgets.history(semesterId, q.accountId);
  }
}

@Module({
  imports: [SemestersModule],
  controllers: [BudgetController],
  providers: [BudgetService],
  exports: [BudgetService],
})
export class BudgetModule {}
