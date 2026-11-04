import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { DEFAULT_PAGE_LIMIT, MAX_PAGE_LIMIT } from '../../common/pagination';
import { PNL_PERIODS, type PnlPeriod } from '../pnl-range';

/** GET /reports/pnl. Format checks for month/year/dates happen in resolvePnlRange (clear messages). */
export class PnlQueryDto {
  @IsOptional()
  @IsIn(PNL_PERIODS)
  period?: PnlPeriod;

  @IsOptional()
  @IsString()
  month?: string;

  @IsOptional()
  @IsString()
  year?: string;

  @IsOptional()
  @IsUUID()
  semesterId?: string;

  @IsOptional()
  @IsString()
  dateFrom?: string;

  @IsOptional()
  @IsString()
  dateTo?: string;

  /** Also list P&L accounts with no activity in the period. */
  @IsOptional()
  @Transform(({ value }: { value: unknown }) =>
    value === 'true' ? true : value === 'false' ? false : value,
  )
  @IsBoolean()
  includeZero?: boolean;
}

/** Drill-down: the P&L range fields plus `limit` / `cursor` (see common/pagination.ts). */
export class PnlEntriesQueryDto extends PnlQueryDto {
  @IsOptional()
  @IsString()
  @MaxLength(500)
  cursor?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(MAX_PAGE_LIMIT)
  limit: number = DEFAULT_PAGE_LIMIT;
}
