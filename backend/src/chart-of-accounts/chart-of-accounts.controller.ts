import { Controller, Get, Query } from '@nestjs/common';
import { ChartOfAccountsService } from './chart-of-accounts.service';
import { ListAccountsQueryDto } from './dto/list-accounts.dto';

/** Read-only Chart of Accounts for the transaction account picker. Both roles. */
@Controller('chart-of-accounts')
export class ChartOfAccountsController {
  constructor(private readonly accounts: ChartOfAccountsService) {}

  @Get()
  list(@Query() query: ListAccountsQueryDto) {
    return this.accounts.tree(query.direction);
  }
}
