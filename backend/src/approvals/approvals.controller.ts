import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { ApprovalStatus, Role } from '@prisma/client';
import { Transform } from 'class-transformer';
import {
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  MaxLength,
} from 'class-validator';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import { ApprovalsService } from './approvals.service';

export class ListApprovalsQueryDto {
  @IsOptional()
  @IsEnum(ApprovalStatus)
  status?: ApprovalStatus;
}

export class RejectApprovalDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  note: string;
}

/** V17: Finance Manager changes that wait for VP Finance. */
@Controller('approvals')
@AuditedInService() // the service audits inside its DB transactions
export class ApprovalsController {
  constructor(private readonly approvals: ApprovalsService) {}

  /** VP Finance and viewers: every request; a Finance Manager: their own. */
  @Get()
  list(@Query() q: ListApprovalsQueryDto, @CurrentUser() user: AuthUser) {
    return this.approvals.list(user, q.status);
  }

  @Get('pending-count')
  async pendingCount() {
    return { pending: await this.approvals.countPending() };
  }

  @Post(':id/approve')
  @Roles(Role.VP_FINANCE)
  @HttpCode(HttpStatus.OK)
  approve(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.approvals.approve(id, { user, ip });
  }

  @Post(':id/reject')
  @Roles(Role.VP_FINANCE)
  @HttpCode(HttpStatus.OK)
  reject(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: RejectApprovalDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.approvals.reject(id, dto.note, { user, ip });
  }

  /** The requester withdraws a waiting request. */
  @Post(':id/cancel')
  @HttpCode(HttpStatus.OK)
  cancel(
    @Param('id', ParseUUIDPipe) id: string,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.approvals.cancel(id, { user, ip });
  }
}
