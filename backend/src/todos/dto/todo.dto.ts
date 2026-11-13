import { TodoPriority, TodoStatus } from '@prisma/client';
import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsEnum,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  ValidateIf,
} from 'class-validator';
import { IsDateOnly, IsMoney } from '../../common/validators';

const toBoolean = ({ value }: { value: unknown }): unknown =>
  value === 'true' ? true : value === 'false' ? false : value;
const toList = ({ value }: { value: unknown }): unknown =>
  typeof value === 'string' ? value.split(',') : value;
/** Present and not null: validate. `null` clears the field. */
const unlessNull = ValidateIf((_, v) => v !== null && v !== undefined);

export class CreateTodoDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  title!: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  description?: string;

  @IsOptional()
  @IsDateOnly()
  dueDate?: string;

  @IsOptional()
  @IsEnum(TodoPriority)
  priority?: TodoPriority;

  /** Defaults to the logged-in user. Someone else: VP Finance only (spec §12). */
  @IsOptional()
  @IsUUID()
  responsibleUserId?: string;

  /** Informational estimate only: never posts. */
  @IsOptional()
  @IsMoney()
  expectedAmount?: string;

  @IsOptional()
  @IsUUID()
  suggestedAccountId?: string;

  /** Who it is about, e.g. who to collect money from. */
  @IsOptional()
  @IsUUID()
  personId?: string;
}

export class UpdateTodoDto {
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(200)
  title?: string;

  @unlessNull
  @IsString()
  @MaxLength(1000)
  description?: string | null;

  @unlessNull
  @IsDateOnly()
  dueDate?: string | null;

  @IsOptional()
  @IsEnum(TodoPriority)
  priority?: TodoPriority;

  @IsOptional()
  @IsEnum(TodoStatus)
  status?: TodoStatus;

  @IsOptional()
  @IsUUID()
  responsibleUserId?: string;

  @unlessNull
  @IsMoney()
  expectedAmount?: string | null;

  @unlessNull
  @IsUUID()
  suggestedAccountId?: string | null;

  @unlessNull
  @IsUUID()
  personId?: string | null;
}

export class ListTodosQueryDto {
  /** One or more statuses, comma-separated. Default: all. */
  @IsOptional()
  @Transform(toList)
  @IsEnum(TodoStatus, { each: true })
  status?: TodoStatus[];

  /** Only mine (responsible = me). */
  @IsOptional()
  @Transform(toBoolean)
  @IsBoolean()
  mine?: boolean;
}
