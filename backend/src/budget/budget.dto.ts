import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsIn,
  IsArray,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { IsDateOnly, IsNonNegativeMoney } from '../common/validators';

const trim = ({ value }: { value: unknown }): unknown =>
  typeof value === 'string' ? value.trim() : value;
const MONTH = /^\d{4}-(0[1-9]|1[0-2])$/;

/** POST /budgets/preview (multipart "file"): which term the file's months belong to. */
export class BudgetPreviewQueryDto {
  /** The year the term starts (2026 for 2026.27). Default: the current term. */
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(2000)
  @Max(2100)
  term?: number;

  /** Semester 1 (from February) or Semester 2 (from August/September). Default: from the file's months. */
  @IsOptional()
  @Type(() => Number)
  @IsIn([1, 2])
  semester?: 1 | 2;
}

export class BudgetLineDto {
  @IsUUID()
  accountId!: string;

  @Matches(MONTH, { message: 'month must look like 2026-02' })
  month!: string;

  /** 0 is allowed: "nothing planned this month" (most cells of a real budget). */
  @IsNonNegativeMoney()
  amount!: string;
}

export class NewSemesterDto {
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(60)
  label!: string;

  @IsDateOnly()
  startDate!: string;

  @IsDateOnly()
  endDate!: string;
}

/** POST /budgets: save a previewed (and maybe edited) budget for a semester. */
export class SaveBudgetDto {
  /** An existing semester… */
  @IsOptional()
  @IsUUID()
  semesterId?: string;

  /** …or a new one (the dates the file's months describe). */
  @IsOptional()
  @ValidateNested()
  @Type(() => NewSemesterDto)
  newSemester?: NewSemesterDto;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(200)
  sourceFileName?: string;

  @IsArray()
  @ArrayMaxSize(5000)
  @ValidateNested({ each: true })
  @Type(() => BudgetLineDto)
  lines!: BudgetLineDto[];
}

/** PATCH /budgets/:semesterId/lines: change one planned amount (kept in the history). */
export class EditBudgetLineDto extends BudgetLineDto {
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  reason?: string;
}

/** GET /budgets/:semesterId?month=2026-02: one month of the semester instead of all of it. */
export class BudgetReportQueryDto {
  @IsOptional()
  @Matches(MONTH, { message: 'month must look like 2026-02' })
  month?: string;
}

export class BudgetHistoryQueryDto {
  @IsOptional()
  @IsUUID()
  accountId?: string;
}
