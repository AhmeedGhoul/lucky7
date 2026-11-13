import {
  BadRequestException,
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  PipeTransform,
  Post,
  Query,
} from '@nestjs/common';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import {
  CreateNcPaymentDto,
  isMonth,
  NcYearQueryDto,
  ReverseNcPaymentDto,
  UpdateNcPayableDto,
} from './dto/nc.dto';
import { NcApprovals } from './nc-approvals';
import { NationalCommitteeService } from './national-committee.service';

class MonthPipe implements PipeTransform<string, string> {
  transform(value: string): string {
    if (!isMonth(value))
      throw new BadRequestException('month must look like 2026-11');
    return value;
  }
}

/**
 * National Committee payments (spec §8). Reads: every role. Calculate and pay-by date: both finance
 * roles (no money moves). Payments and reversals: both finance roles; a Finance Manager's go to
 * VP Finance for approval (V17). Viewers are refused every write by RolesGuard.
 */
@Controller('national-committee')
@AuditedInService()
export class NationalCommitteeController {
  constructor(
    private readonly nc: NationalCommitteeService,
    private readonly gate: NcApprovals,
  ) {}

  @Get()
  year(@Query() q: NcYearQueryDto) {
    return this.nc.year(q.year);
  }

  @Get(':month')
  async get(@Param('month', MonthPipe) month: string) {
    const [detail, pendingApprovals] = await Promise.all([
      this.nc.get(month),
      this.gate.pendingFor(month),
    ]);
    return { ...detail, pendingApprovals };
  }

  @Post(':month/calculate')
  @HttpCode(HttpStatus.OK)
  calculate(
    @Param('month', MonthPipe) month: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.nc.calculate(month, { user, ip });
  }

  @Patch(':month')
  setDueDate(
    @Param('month', MonthPipe) month: string,
    @Body() dto: UpdateNcPayableDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.nc.setDueDate(month, dto, { user, ip });
  }

  @Post(':month/payments')
  pay(
    @Param('month', MonthPipe) month: string,
    @Body() dto: CreateNcPaymentDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.pay(month, dto, { user, ip });
  }

  @Post('payments/:id/reverse')
  @HttpCode(HttpStatus.OK)
  reverse(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReverseNcPaymentDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.reverse(id, dto.reason, { user, ip });
  }
}
