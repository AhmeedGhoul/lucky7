import {
  PaymentSource,
  TransactionStatus,
  TransactionType,
} from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsEnum,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { type Period, PERIODS } from '../../common/dates';
import { IsDateOnly } from '../../common/validators';

const toArray = ({ value }: { value: unknown }): unknown =>
  value === undefined ? undefined : Array.isArray(value) ? value : [value];
const toBoolean = ({ value }: { value: unknown }): unknown =>
  value === 'true' ? true : value === 'false' ? false : value;

/** Query string of GET /transactions (spec §4.5). */
export class ListTransactionsQueryDto {
  /** A named period in Tunis time. Mutually exclusive with dateFrom/dateTo. */
  @IsOptional()
  @IsIn(PERIODS)
  period?: Period;

  @IsOptional()
  @IsDateOnly()
  dateFrom?: string;

  @IsOptional()
  @IsDateOnly()
  dateTo?: string;

  @IsOptional()
  @IsEnum(TransactionType)
  type?: TransactionType;

  @IsOptional()
  @IsUUID()
  accountId?: string;

  /** Matches the payer/payee OR the member. */
  @IsOptional()
  @IsUUID()
  personId?: string;

  @IsOptional()
  @IsUUID()
  responsibleUserId?: string;

  /** Repeatable: ?status=DRAFT&status=PENDING */
  @IsOptional()
  @Transform(toArray)
  @IsEnum(TransactionStatus, { each: true })
  status?: TransactionStatus[];

  @IsOptional()
  @IsEnum(PaymentSource)
  paymentSource?: PaymentSource;

  @IsOptional()
  @Transform(toBoolean)
  @IsBoolean()
  hasProof?: boolean;

  /**
   * V12: also count exchange payments (not reversed) as income in dailyTotals / totals.
   * The app sends it exactly when it shows them as read-only rows (no filter that excludes them).
   */
  @IsOptional()
  @Transform(toBoolean)
  @IsBoolean()
  includeExchange?: boolean;

  /** Search in description, payer/payee name and member name. */
  @IsOptional()
  @IsString()
  @MaxLength(100)
  q?: string;

  @IsOptional()
  @IsIn(['date', 'amount'])
  sort: 'date' | 'amount' = 'date';

  @IsOptional()
  @IsIn(['asc', 'desc'])
  order: 'asc' | 'desc' = 'desc';

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  page: number = 1;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(100)
  pageSize: number = 50;
}
