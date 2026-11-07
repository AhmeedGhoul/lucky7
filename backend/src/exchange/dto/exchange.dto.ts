import {
  ExchangeCategory,
  ExchangeDirection,
  ExchangeDuration,
} from '@prisma/client';
import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsEnum,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export const PAYMENT_STATUSES = [
  'TO_BE_SET',
  'UNPAID',
  'PARTIAL',
  'PAID',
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
}

/** GET /exchange/sync-runs */
export class ListSyncRunsQueryDto extends PageQueryDto {
  @IsOptional()
  @IsEnum(ExchangeDirection)
  stream?: ExchangeDirection;
}
