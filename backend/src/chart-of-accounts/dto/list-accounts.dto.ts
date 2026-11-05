import { IsIn, IsOptional } from 'class-validator';
import type { AccountDirection } from '../chart-of-accounts.tree';

/** Query of GET /chart-of-accounts. */
export class ListAccountsQueryDto {
  /** income: revenue + contra-revenue; expense: direct cost, expense, overhead, affiliation fee, loss. */
  @IsOptional()
  @IsIn(['income', 'expense'])
  direction?: AccountDirection;
}
