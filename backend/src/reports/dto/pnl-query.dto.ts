import { Transform } from 'class-transformer';
import { IsBoolean, IsIn, IsOptional, IsString, IsUUID } from 'class-validator';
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
