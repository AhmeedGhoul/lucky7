import {
  ConflictException,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { ExchangeSyncTrigger, Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import {
  ListParticipantsQueryDto,
  ListSyncRunsQueryDto,
} from './dto/exchange.dto';
import { ExchangeSyncService } from './exchange-sync.service';
import { ExchangeService, toRunView } from './exchange.service';

/**
 * Exchange participants synced from GIS. Reads: both roles. Manual sync: VP Finance only.
 * Nothing here posts to the ledger.
 */
@Controller('exchange')
@AuditedInService()
export class ExchangeController {
  constructor(
    private readonly exchange: ExchangeService,
    private readonly sync: ExchangeSyncService,
  ) {}

  @Get('participants')
  list(@Query() query: ListParticipantsQueryDto) {
    return this.exchange.list(query);
  }

  @Get('participants/:id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.exchange.get(id);
  }

  /** "Sync now": runs OGX then ICX. Every run is in the sync log, with the VP as trigger. */
  @Post('sync')
  @Roles(Role.VP_FINANCE)
  @HttpCode(HttpStatus.OK)
  async runSync(@CurrentUser() user: AuthUser) {
    if (!this.sync.enabled)
      throw new ConflictException(
        'The GIS sync is turned off (EXCHANGE_SYNC_ENABLED=false)',
      );
    const runs = await this.sync.runAll(ExchangeSyncTrigger.MANUAL, user.id);
    return { runs: runs.map(toRunView) };
  }

  @Get('sync-runs')
  syncRuns(@Query() query: ListSyncRunsQueryDto) {
    return this.exchange.syncRuns(query);
  }
}
