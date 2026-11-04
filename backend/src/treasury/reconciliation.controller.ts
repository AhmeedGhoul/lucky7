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
import { Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import {
  CreateReconciliationDto,
  ListReconciliationsQueryDto,
  ResolutionDto,
} from './dto/treasury.dto';
import { ReconciliationService } from './reconciliation.service';

/** Spec §6.3. Both roles record counts; only VP Finance decides on a difference. */
@Controller('treasury/reconciliations')
@AuditedInService()
export class ReconciliationController {
  constructor(private readonly reconciliations: ReconciliationService) {}

  @Post()
  create(
    @Body() dto: CreateReconciliationDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.reconciliations.create(dto, { user, ip });
  }

  @Get()
  list(@Query() query: ListReconciliationsQueryDto) {
    return this.reconciliations.list(query);
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.reconciliations.get(id);
  }

  @Post(':id/confirm-shortage')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.VP_FINANCE)
  confirmShortage(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResolutionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.reconciliations.confirmShortage(id, dto.resolution, {
      user,
      ip,
    });
  }

  @Post(':id/resolve')
  @HttpCode(HttpStatus.OK)
  @Roles(Role.VP_FINANCE)
  resolve(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResolutionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.reconciliations.resolve(id, dto.resolution, { user, ip });
  }
}
