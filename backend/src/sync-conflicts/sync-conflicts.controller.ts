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
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import {
  ListConflictsQueryDto,
  ReportConflictDto,
  ResolveConflictDto,
} from './sync-conflicts.dto';
import { SyncConflictsService } from './sync-conflicts.service';

/**
 * V31: conflicts between an edit made offline and a newer version on the server. Both finance roles
 * report and decide (within the rules in the service); viewers only read (RolesGuard).
 */
@Controller('sync-conflicts')
@AuditedInService()
export class SyncConflictsController {
  constructor(private readonly conflicts: SyncConflictsService) {}

  @Post()
  report(
    @Body() dto: ReportConflictDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.conflicts.report(dto, { user, ip });
  }

  @Get()
  list(@Query() query: ListConflictsQueryDto, @CurrentUser() user: AuthUser) {
    return this.conflicts.list(query, user);
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string, @CurrentUser() user: AuthUser) {
    return this.conflicts.get(id, user);
  }

  @Post(':id/resolve')
  @HttpCode(HttpStatus.OK)
  resolve(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ResolveConflictDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.conflicts.resolve(id, dto.resolution, { user, ip });
  }
}
