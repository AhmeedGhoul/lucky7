import {
  Body,
  Controller,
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
import { AuditedInService } from '../audit/audit.decorator';
import { parseIfMatch } from '../common/stale-version';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { ListTransactionsQueryDto } from './dto/list-transactions.dto';
import {
  CreateTransactionDto,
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
