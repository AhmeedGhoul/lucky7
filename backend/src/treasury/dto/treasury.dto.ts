import { Transform, Type } from 'class-transformer';
import {
  ArrayMinSize,
  IsArray,
  IsIn,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  ValidateNested,
} from 'class-validator';
import { type Period, PERIODS } from '../../common/dates';
import {
  IsDateOnly,
  IsMoney,
  IsNonNegativeMoney,
} from '../../common/validators';
import { LOCATIONS, type TreasuryLocation } from '../locations';
import { CursorQueryDto } from '../../common/pagination';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

/** Fields every movement has. */
class MovementBaseDto {
  @IsMoney()
  amount: string;

  /** Defaults to today (Tunis time). */
  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class TransferDto extends MovementBaseDto {
  @IsIn(LOCATIONS)
  fromLocation: TreasuryLocation;

  @IsIn(LOCATIONS)
  toLocation: TreasuryLocation;
}

/**
 * Why money enters/leaves the LC (spec §6.2). REVENUE / EXPENSE are accepted by validation
 * only so the service can answer with a helpful "use the transaction book" message.
 */
export const DEPOSIT_NATURES = [
  'TRANSFER',
  'LOAN',
  'CORRECTION',
  'REVENUE',
] as const;
export const WITHDRAWAL_NATURES = [
  'TRANSFER',
  'LOAN',
  'CORRECTION',
  'EXPENSE',
] as const;

class DepositOrWithdrawalDto extends MovementBaseDto {
  /** The bank account or petty cash the money enters (deposit) / leaves (withdrawal). */
  @IsIn(LOCATIONS)
  location: TreasuryLocation;

  /** For nature TRANSFER: the other LC location involved. */
  @IsOptional()
  @IsIn(LOCATIONS)
  counterLocation?: TreasuryLocation;

  /** For nature LOAN: who lent the money (any Person). */
  @IsOptional()
  @IsUUID()
  lenderId?: string;

  /** For nature CORRECTION: required explanation. */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  reason?: string;
}

export class DepositDto extends DepositOrWithdrawalDto {
  @IsIn(DEPOSIT_NATURES)
  nature: (typeof DEPOSIT_NATURES)[number];
}

export class WithdrawalDto extends DepositOrWithdrawalDto {
  @IsIn(WITHDRAWAL_NATURES)
  nature: (typeof WITHDRAWAL_NATURES)[number];
}

export class HandoverDto extends MovementBaseDto {
  @IsUUID()
  memberId: string;

  @IsIn(LOCATIONS)
  toLocation: TreasuryLocation;
}

export class ReimbursementExpenseDto {
  @IsUUID()
  transactionId: string;

  /** Defaults to everything still owed on that expense. */
  @IsOptional()
  @IsMoney()
  amount?: string;
}

/** The total is the sum of the linked expenses' amounts, so there is no separate `amount`. */
export class ReimbursementDto {
  @IsUUID()
  memberId: string;

  @IsIn(LOCATIONS)
  fromLocation: TreasuryLocation;

  @IsArray()
  @ArrayMinSize(1)
  @ValidateNested({ each: true })
  @Type(() => ReimbursementExpenseDto)
  expenses: ReimbursementExpenseDto[];

  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class AdvanceDto extends MovementBaseDto {
  @IsUUID()
  memberId: string;

  @IsIn(LOCATIONS)
  fromLocation: TreasuryLocation;
}

export class AdvanceReturnDto extends MovementBaseDto {
  @IsUUID()
  memberId: string;

  @IsIn(LOCATIONS)
  toLocation: TreasuryLocation;
}

export class OpeningBalanceDto extends MovementBaseDto {
  @IsIn(LOCATIONS)
  location: TreasuryLocation;
}

/** V42: POST /treasury/term-openings — the current term starts as it is, or from a new value. */
export class TermOpeningDto {
  @IsIn(LOCATIONS)
  location: TreasuryLocation;

  @IsIn(['KEEP', 'SET'])
  mode: 'KEEP' | 'SET';

  /** For SET: the starting value (0 or more). */
  @IsOptional()
  @IsNonNegativeMoney()
  amount?: string;
}

export class ReasonDto {
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason: string;
}

/** Location history: a period or dates, plus `limit` / `cursor`. */
export class HistoryQueryDto extends CursorQueryDto {
  @IsOptional()
  @IsIn(PERIODS)
  period?: Period;

  @IsOptional()
  @IsDateOnly()
  dateFrom?: string;

  @IsOptional()
  @IsDateOnly()
  dateTo?: string;

  /** V41: 'desc' lists newest first (the apps); default 'asc' keeps older apps working. */
  @IsOptional()
  @IsIn(['asc', 'desc'])
  order?: 'asc' | 'desc';
}

export class CreateReconciliationDto {
  @IsIn(LOCATIONS)
  location: TreasuryLocation;

  /** Physical count (petty cash) or bank statement balance. */
  @IsNonNegativeMoney()
  countedBalance: string;

  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(1000)
  explanation?: string;
}

export class ResolutionDto {
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(1000)
  resolution: string;
}

/** Newest first, plus `limit` / `cursor`. */
export class ListReconciliationsQueryDto extends CursorQueryDto {
  @IsOptional()
  @IsIn(LOCATIONS)
  location?: TreasuryLocation;

  @IsOptional()
  @IsIn(['UNDER_INVESTIGATION', 'CONFIRMED_SHORTAGE', 'RESOLVED_NO_LOSS'])
  status?: 'UNDER_INVESTIGATION' | 'CONFIRMED_SHORTAGE' | 'RESOLVED_NO_LOSS';
}
