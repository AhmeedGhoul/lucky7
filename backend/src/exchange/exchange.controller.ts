import {
  Body,
  ConflictException,
  Controller,
  ForbiddenException,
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
import { Roles, ViewerCanWrite } from '../auth/decorators/roles.decorator';
import {
  CreateExchangePaymentDto,
  ListParticipantsQueryDto,
  ListPaymentsByDateQueryDto,
  ListSyncRunsQueryDto,
  ReapprovalDto,
  ReverseExchangePaymentDto,
  SyncDto,
  UpdateCollectionDto,
} from './dto/exchange.dto';
import { ExchangeApprovals } from './exchange-approvals';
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
    private readonly gate: ExchangeApprovals,
  ) {}

  /** Record a payment (both roles). Posts one balanced entry. */
  @Post('participants/:id/payments')
  createPayment(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CreateExchangePaymentDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.payment(id, dto, { user, ip });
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
    return this.gate.reversePayment(paymentId, dto.reason, { user, ip });
  }

  /** Amount due (VP Finance only, with a reason) and contract signed (both roles). */
  @Patch('participants/:id/collection')
  updateCollection(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateCollectionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.collection(id, dto, { user, ip });
  }

  /** V22: re-approved OGX participant (amount due 0, not counted by the NC) and "reported to the NC". */
  @Patch('participants/:id/reapproval')
  reapproval(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReapprovalDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.reapproval(id, dto, { user, ip });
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
  /**
   * "Sync now" (VP Finance only, A18), or with `month` a month load for the Operations
   * month bar (V13: both finance roles; the list should show what GIS has for that month).
   */
  @Post('sync')
  @Roles(Role.VP_FINANCE, Role.FINANCE_MANAGER, Role.VIEWER)
  @ViewerCanWrite() // a month load only brings GIS data in to look at (V15)
  @HttpCode(HttpStatus.OK)
  async runSync(@Body() dto: SyncDto, @CurrentUser() user: AuthUser) {
    if (!dto.month && user.role !== Role.VP_FINANCE)
      throw new ForbiddenException('Only VP Finance can start a full sync');
    if (!this.sync.enabled)
      throw new ConflictException(
        'The GIS sync is turned off (EXCHANGE_SYNC_ENABLED=false)',
      );
    if (dto.month) {
      const { runs, reused } = await this.sync.runMonth(dto.month, user.id);
      return { runs: runs.map(toRunView), reused };
    }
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
