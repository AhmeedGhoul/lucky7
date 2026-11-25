import {
  ExchangeCategory,
  ExchangeDirection,
  ExchangeDuration,
  ExchangePaymentMethod,
} from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsEnum,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';
import { PROGRAMME_GROUPS, type ProgrammeGroup } from '../list-filters';
import {
  IsDateOnly,
  IsMoney,
  IsNonNegativeMoney,
} from '../../common/validators';

export const PAYMENT_STATUSES = [
  'TO_BE_SET',
  'UNPAID',
  'PARTIAL',
  'PAID',
  'REAPPROVED',
] as const;
export type PaymentStatus = (typeof PAYMENT_STATUSES)[number];

const toBoolean = ({ value }: { value: unknown }): unknown =>
  value === 'true' ? true : value === 'false' ? false : value;

class PageQueryDto {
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

/** GET /exchange/participants */
export class ListParticipantsQueryDto extends PageQueryDto {
  @IsOptional()
  @IsEnum(ExchangeDirection)
  direction?: ExchangeDirection;

  @IsOptional()
  @IsEnum(ExchangeCategory)
  category?: ExchangeCategory;

  @IsOptional()
  @IsEnum(ExchangeDuration)
  duration?: ExchangeDuration;

  @IsOptional()
  @IsIn(PAYMENT_STATUSES)
  paymentStatus?: PaymentStatus;

  @IsOptional()
  @Transform(toBoolean)
  @IsBoolean()
  needsReview?: boolean;

  /** Search in name, application id and opportunity title (case-insensitive). */
  @IsOptional()
  @IsString()
  @MaxLength(100)
  search?: string;

  /** Participants linked to this person (People -> Operations). */
  @IsOptional()
  @IsUUID()
  personId?: string;

  /** V11: "YYYY-MM": participants approved (OGX) / realized (ICX) that month, Tunis time. */
  @IsOptional()
  @Matches(/^\d{4}-(0[1-9]|1[0-2])$/, { message: 'month must be YYYY-MM' })
  month?: string;

  /** V41: a date range on the same stream date (approved / realized), inclusive, Tunis days. */
  @IsOptional()
  @IsDateOnly()
  dateFrom?: string;

  @IsOptional()
  @IsDateOnly()
  dateTo?: string;

  /** V11: GV, GT (GTa + GTe) or UNKNOWN (no category yet). */
  @IsOptional()
  @IsIn(PROGRAMME_GROUPS)
  programme?: ProgrammeGroup;
}

/** GET /exchange/payments: payments in a date range (read-only rows of the Transactions list). */
export class ListPaymentsByDateQueryDto {
  @IsOptional()
  @IsDateOnly()
  dateFrom?: string;

  @IsOptional()
  @IsDateOnly()
  dateTo?: string;
}

/** GET /exchange/sync-runs */
export class ListSyncRunsQueryDto extends PageQueryDto {
  @IsOptional()
  @IsEnum(ExchangeDirection)
  stream?: ExchangeDirection;
}

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

/** POST /exchange/participants/:id/payments (VP §8). */
export class CreateExchangePaymentDto {
  /** Decimal string, 0 or more (V41: 0 = recorded, nothing paid, nothing posts), at most 3 decimals. */
  @IsNonNegativeMoney()
  amount: string;

  /** Default: today in Tunisia (A12). */
  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsEnum(ExchangePaymentMethod)
  method: ExchangePaymentMethod;

  /** "Collected by / cash holder": optional, only with CASH (VP §8.2). */
  @IsOptional()
  @IsUUID()
  collectedByMemberId?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  description?: string;
}

export class ReverseExchangePaymentDto {
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason: string;
}

/** PATCH /exchange/participants/:id/collection */
export class UpdateCollectionDto {
  /** VP Finance only; needs `reason`. */
  @IsOptional()
  @IsMoney()
  expectedAmount?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason?: string;

  /** A13: optional Yes/No; null clears it. No (or null) also clears the holder. */
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsBoolean()
  contractSigned?: boolean | null;

  /** V10: the person who keeps the signed contract (any active person); null clears it. */
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  contractHolderId?: string | null;
}

/**
 * PATCH /exchange/participants/:id/reapproval (V22, OGX only). `reapproved: true` sets the amount
 * due to 0 and takes the APD out of the National Committee count; `false` undoes it.
 * `reportedToNc` records that the National Committee was told.
 */
export class ReapprovalDto {
  @IsOptional()
  @IsBoolean()
  reapproved?: boolean;

  @IsOptional()
  @IsBoolean()
  reportedToNc?: boolean;
}

/** POST /exchange/sync. With `month`: load that month from GIS (V13, both roles). */
export class SyncDto {
  @IsOptional()
  @Matches(/^\d{4}-(0[1-9]|1[0-2])$/, { message: 'month must be YYYY-MM' })
  month?: string;
}
