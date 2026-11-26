import { CursorQueryDto } from '../common/pagination';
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
  Post,
  Query,
} from '@nestjs/common';
import { Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import {
  AdvanceDto,
  AdvanceReturnDto,
  DepositDto,
  HandoverDto,
  TermOpeningDto,
  HistoryQueryDto,
  OpeningBalanceDto,
  ReasonDto,
  ReimbursementDto,
  TransferDto,
  WithdrawalDto,
} from './dto/treasury.dto';
import { isLocation } from './locations';
import { TreasuryApprovals } from './treasury-approvals';
import { TreasuryService } from './treasury.service';

/**
 * Treasury operations (spec §5.2–5.4, §6). Both roles, except opening balances (VP only).
 * A Finance Manager's operation waits for VP Finance (V17): the answer is then `{ approval }`.
 */
@Controller('treasury')
@AuditedInService() // the service audits inside each DB transaction
export class TreasuryController {
  constructor(
    private readonly treasury: TreasuryService,
    private readonly gate: TreasuryApprovals,
  ) {}

  @Post('transfers')
  transfer(
    @Body() dto: TransferDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('transfer', dto, { user, ip });
  }

  @Post('deposits')
  deposit(
    @Body() dto: DepositDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('deposit', dto, { user, ip });
  }

  @Post('withdrawals')
  withdrawal(
    @Body() dto: WithdrawalDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('withdrawal', dto, { user, ip });
  }

  @Post('handovers')
  handover(
    @Body() dto: HandoverDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('handover', dto, { user, ip });
  }

  @Post('reimbursements')
  reimbursement(
    @Body() dto: ReimbursementDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('reimbursement', dto, { user, ip });
  }

  @Post('advances')
  advance(
    @Body() dto: AdvanceDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('advance', dto, { user, ip });
  }

  @Post('advance-returns')
  advanceReturn(
    @Body() dto: AdvanceReturnDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.run('advanceReturn', dto, { user, ip });
  }

  /** V42: the current term and the VP's starting choice per location. Every role reads it. */
  @Get('term')
  term() {
    return this.treasury.termStatus();
  }

  /** V42: VP Finance starts the term with the balance as it is (KEEP) or a new value (SET). */
  @Post('term-openings')
  @Roles(Role.VP_FINANCE)
  termOpening(
    @Body() dto: TermOpeningDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.treasury.setTermOpening(dto, { user, ip });
  }

  @Post('opening-balances')
  @Roles(Role.VP_FINANCE)
  openingBalance(
    @Body() dto: OpeningBalanceDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.treasury.openingBalance(dto, { user, ip });
  }

  @Post('movements/:id/reverse')
  @HttpCode(HttpStatus.OK)
  reverse(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReasonDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.gate.reverse(id, dto.reason, { user, ip });
  }

  /** V14: the treasury activity log (every operation, newest first). */
  @Get('movements')
  activity(@Query() query: CursorQueryDto) {
    return this.treasury.activity(query);
  }

  @Get('movements/:id')
  getMovement(@Param('id', ParseUUIDPipe) id: string) {
    return this.treasury.getMovement(id);
  }

  @Get('balances')
  balances() {
    return this.treasury.balances();
  }

  /** Per-person held funds, amounts owed to members and open advances (spec §3.2). */
  @Get('member-positions')
  memberPositions() {
    return this.treasury.memberPositions();
  }

  @Get('locations/:location/movements')
  history(
    @Param('location') location: string,
    @Query() query: HistoryQueryDto,
  ) {
    if (!isLocation(location)) {
      throw new BadRequestException(
        'location must be BANK_1, BANK_2 or PETTY_CASH',
      );
    }
    return this.treasury.history(location, query);
  }

  @Get('members/:personId/balances')
  memberBalances(@Param('personId', ParseUUIDPipe) personId: string) {
    return this.treasury.memberBalances(personId);
  }
}
