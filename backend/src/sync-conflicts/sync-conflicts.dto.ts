import { SyncConflictResolution, SyncConflictStatus } from '@prisma/client';
import {
  IsDateString,
  IsEnum,
  IsIn,
  IsNotEmpty,
  IsObject,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
} from 'class-validator';

/** The kinds of record whose edits carry a version (If-Match) and can clash. */
export const CONFLICT_ENTITIES = ['transaction', 'todo'] as const;

export class ReportConflictDto {
  /** The phone's change id plus attempt, e.g. "<uuid>:2". */
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  clientChangeId!: string;

  @IsIn(CONFLICT_ENTITIES)
  entityType!: (typeof CONFLICT_ENTITIES)[number];

  @IsOptional()
  @IsUUID()
  entityId?: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(300)
  label!: string;

  @IsOptional()
  @IsObject()
  attempted?: Record<string, unknown>;

  @IsOptional()
  @IsUUID()
  changedById?: string;

  @IsOptional()
  @IsDateString()
  changedAt?: string;
}

export class ListConflictsQueryDto {
  /** Default: open ones. */
  @IsOptional()
  @IsIn(['OPEN', 'RESOLVED', 'ALL'])
  status?: SyncConflictStatus | 'ALL';
}

export class ResolveConflictDto {
  @IsEnum(SyncConflictResolution)
  resolution!: SyncConflictResolution;
}
