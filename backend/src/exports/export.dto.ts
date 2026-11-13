import { Transform } from 'class-transformer';
import { IsIn, IsOptional, IsUUID } from 'class-validator';
import { IsDateOnly } from '../common/validators';

/** The sheets a person can pick. Leaving `sections` out exports all of them. */
export const EXPORT_SECTIONS = [
  'summary',
  'transactions',
  'journal',
  'pnl',
  'treasury',
  'people',
  'exchange',
  'dm',
  'todos',
  'accounts',
] as const;
export type ExportSection = (typeof EXPORT_SECTIONS)[number];

const csv = ({ value }: { value: unknown }): unknown =>
  typeof value === 'string'
    ? value
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean)
    : value;

/** GET /exports/xlsx. Dates are inclusive Tunis calendar days. */
export class ExportQueryDto {
  @IsDateOnly()
  dateFrom!: string;

  @IsDateOnly()
  dateTo!: string;

  @IsOptional()
  @Transform(csv)
  @IsIn(EXPORT_SECTIONS, { each: true })
  sections?: ExportSection[];

  /** Transactions: Income or Expense. */
  @IsOptional()
  @IsIn(['INCOME', 'EXPENSE'])
  type?: 'INCOME' | 'EXPENSE';

  /** Transactions: Draft, Pending, Done or Reversed. */
  @IsOptional()
  @IsIn(['DRAFT', 'PENDING', 'DONE', 'VOIDED'])
  status?: 'DRAFT' | 'PENDING' | 'DONE' | 'VOIDED';

  /** Transactions and journal lines on one account. */
  @IsOptional()
  @IsUUID()
  accountId?: string;

  /** Transactions, journal lines, treasury operations and payments that involve one person. */
  @IsOptional()
  @IsUUID()
  personId?: string;

  /** Bank 1, Bank 2 or Petty Cash: transactions paid there and treasury operations touching it. */
  @IsOptional()
  @IsIn(['BANK_1', 'BANK_2', 'PETTY_CASH'])
  location?: 'BANK_1' | 'BANK_2' | 'PETTY_CASH';

  /** Exchange: outgoing or incoming only. */
  @IsOptional()
  @IsIn(['OGX', 'ICX'])
  direction?: 'OGX' | 'ICX';
}
