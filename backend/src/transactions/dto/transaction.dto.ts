import {
  PaymentSource,
  TransactionStatus,
  TransactionType,
} from '@prisma/client';
import { Transform } from 'class-transformer';
import {
  IsEnum,
  IsIn,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  ValidateIf,
} from 'class-validator';
import { IsDateOnly, IsMoney } from '../../common/validators';
import { PAYMENT_METHODS, PaymentMethod } from '../transaction-rules';

/** Statuses a client may set. VOIDED is only reached through POST /transactions/:id/reverse. */
export const SETTABLE_STATUSES = [
  TransactionStatus.DRAFT,
  TransactionStatus.PENDING,
  TransactionStatus.DONE,
] as const;
export type SettableStatus = (typeof SETTABLE_STATUSES)[number];

const trimOrNull = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() || null : value;

/**
 * Fields shared by create and update. People fields use the spec's words:
 * - Income:  payerId (who paid the LC), receivedByMemberId (member who collected it)
 * - Expense: payeeId (supplier / who received the money), paidByMemberId (member who paid)
 * Sending an expense field on an income (or the reverse) is rejected by the service.
 * `null` clears an optional field on update.
 */
class TransactionFieldsDto {
  @IsOptional()
  @IsDateOnly()
  date?: string;

  @IsOptional()
  @Transform(trimOrNull)
  @ValidateIf((_, v) => v !== null)
  @IsString()
  @MaxLength(500)
  description?: string | null;

  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsEnum(PaymentSource)
  paymentSource?: PaymentSource | null;

  /**
   * Bank 1 / Bank 2 / Cash (VP decision V1). The server derives paymentSource from it and the
   * member field (sourceFromMethod). Send either paymentMethod or paymentSource, not both.
   */
  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsIn(PAYMENT_METHODS)
  paymentMethod?: PaymentMethod | null;

  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  payerId?: string | null;

  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  receivedByMemberId?: string | null;

  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  payeeId?: string | null;

  @IsOptional()
  @ValidateIf((_, v) => v !== null)
  @IsUUID()
  paidByMemberId?: string | null;

  @IsOptional()
  @IsUUID()
  responsibleUserId?: string;

  @IsOptional()
  @IsIn(SETTABLE_STATUSES)
  status?: SettableStatus;
}

// Note: amount/accountId are declared separately in each subclass, because class-validator
// merges parent decorators: an @IsOptional() in the parent would make them optional on create.

export class CreateTransactionDto extends TransactionFieldsDto {
  @IsEnum(TransactionType)
  type: TransactionType;

  @IsMoney()
  amount: string;

  @IsUUID()
  accountId: string;
}

/** The type can't change after creation (create a new transaction instead). */
export class UpdateTransactionDto extends TransactionFieldsDto {
  @IsOptional()
  @IsMoney()
  amount?: string;

  @IsOptional()
  @IsUUID()
  accountId?: string;
}

export class ReverseTransactionDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason: string;
}

/** V33: the reason is required when VP Finance deletes a Done or reversed transaction. */
export class DeleteTransactionDto {
  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string;
}

/**
 * V33: VP Finance corrects a Done transaction: the full corrected record (its type cannot change; a
 * `status` sent is ignored: the correction is Done) and the reason, shown on the reversal.
 */
export class CorrectTransactionDto extends CreateTransactionDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(500)
  reason!: string;
}
