import { Type } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { IsDateOnly, IsMoney } from '../../common/validators';

export const MONTH_RE = /^\d{4}-(0[1-9]|1[0-2])$/;
export const NC_LOCATIONS = ['BANK_1', 'BANK_2', 'PETTY_CASH'] as const;
export type NcLocation = (typeof NC_LOCATIONS)[number];

/** GET /national-committee?year=2026 */
export class NcYearQueryDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(2020)
  @Max(2100)
  year?: number;
}

/** PATCH /national-committee/:month: move the "pay by" date ("we pay it next month"). */
export class UpdateNcPayableDto {
  @IsDateOnly()
  dueDate!: string;
}

/** POST /national-committee/:month/payments */
export class CreateNcPaymentDto {
  @IsMoney()
  amount!: string;

  /** Defaults to today (Tunis). */
  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsIn(NC_LOCATIONS)
  location!: NcLocation;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class ReverseNcPaymentDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason!: string;
}

export function isMonth(value: string): boolean {
  return MONTH_RE.test(value);
}
