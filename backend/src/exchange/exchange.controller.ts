import {
  Body,
  ConflictException,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { ExchangeSyncTrigger, Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import {
  CreateExchangePaymentDto,
  ListParticipantsQueryDto,
  ListPaymentsByDateQueryDto,
  ListSyncRunsQueryDto,
  ReverseExchangePaymentDto,
  UpdateCollectionDto,
} from './dto/exchange.dto';
import { ExchangePaymentsService } from './exchange-payments.service';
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
    private readonly payments: ExchangePaymentsService,
  ) {}

  /** Record a payment (both roles). Posts one balanced entry. */
  @Post('participants/:id/payments')
  createPayment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CreateExchangePaymentDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.payments.create(id, dto, { user, ip });
  }

  /** Reverse a payment with a reason (both roles, like reversing a transaction). */
  @Post('payments/:paymentId/reverse')
  @HttpCode(HttpStatus.OK)
  reversePayment(
    @Param('paymentId', ParseUUIDPipe) paymentId: string,
    @Body() dto: ReverseExchangePaymentDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.payments.reverse(paymentId, dto.reason, { user, ip });
  }

  /** Amount due (VP Finance only, with a reason) and contract signed (both roles). */
  @Patch('participants/:id/collection')
  updateCollection(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateCollectionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.payments.updateCollection(id, dto, { user, ip });
  }

  @Get('participants')
  list(@Query() query: ListParticipantsQueryDto) {
    return this.exchange.list(query);
  }

  @Get('payments')
  paymentsByDate(@Query() query: ListPaymentsByDateQueryDto) {
    return this.exchange.paymentsByDate(query);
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
  async syncRuns(@Query() query: ListSyncRunsQueryDto) {
    return {
      ...(await this.exchange.syncRuns(query)),
      syncEnabled: this.sync.enabled,
    };
  }
}
