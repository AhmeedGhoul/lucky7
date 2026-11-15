import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  HttpCode,
  HttpStatus,
  Ip,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
} from '@nestjs/common';
import { Role } from '@prisma/client';
import { AuditedInService } from '../audit/audit.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import { parseIfMatch } from '../common/stale-version';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { ListTransactionsQueryDto } from './dto/list-transactions.dto';
import {
  CorrectTransactionDto,
  CreateTransactionDto,
  DeleteTransactionDto,
  ReverseTransactionDto,
  UpdateTransactionDto,
} from './dto/transaction.dto';
import { TransactionsService } from './transactions.service';

/**
 * Manual transaction book (spec §4). Both roles may use it; the service enforces that
 * only VP Finance changes the responsible user.
 */
@Controller('transactions')
@AuditedInService() // the service audits inside its DB transactions (and audits refused changes)
export class TransactionsController {
  constructor(private readonly transactions: TransactionsService) {}

  @Post()
  create(
    @Body() dto: CreateTransactionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.transactions.create(dto, { user, ip });
  }

  @Get()
  list(@Query() query: ListTransactionsQueryDto) {
    return this.transactions.list(query);
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.transactions.get(id);
  }

  @Patch(':id')
  update(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateTransactionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
    @Headers('if-match') ifMatch?: string,
  ) {
    return this.transactions.update(
      id,
      dto,
      { user, ip },
      parseIfMatch(ifMatch),
    );
  }

  /** V33: Draft / Pending: both finance roles; Done or reversed: VP Finance, with a reason. */
  @Delete(':id')
  @HttpCode(HttpStatus.NO_CONTENT)
  remove(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: DeleteTransactionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.transactions.delete(id, dto?.reason, { user, ip });
  }

  /** V33: VP Finance corrects a Done transaction (reversed and re-posted in one step). */
  @Post(':id/correct')
  @Roles(Role.VP_FINANCE)
  correct(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CorrectTransactionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.transactions.correct(id, dto, { user, ip });
  }

  @Post(':id/reverse')
  @HttpCode(HttpStatus.OK)
  reverse(
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ReverseTransactionDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.transactions.reverse(id, dto.reason, { user, ip });
  }
}
