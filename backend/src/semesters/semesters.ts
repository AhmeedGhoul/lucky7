import {
  BadRequestException,
  Body,
  ConflictException,
  Controller,
  Get,
  Injectable,
  Ip,
  Module,
  Post,
} from '@nestjs/common';
import { Role, Semester } from '@prisma/client';
import { Transform } from 'class-transformer';
import { IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { AuditedInService } from '../audit/audit.decorator';
import { AuditService } from '../audit/audit.service';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { Roles } from '../auth/decorators/roles.decorator';
import { formatDateOnly, parseDateOnly } from '../common/dates';
import { IsDateOnly } from '../common/validators';
import { PrismaService } from '../prisma/prisma.service';

export class CreateSemesterDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(60)
  label: string;

  @IsDateOnly()
  startDate: string;

  @IsDateOnly()
  endDate: string;
}

export function toSemesterView(s: Semester) {
  return {
    id: s.id,
    label: s.label,
    startDate: formatDateOnly(s.startDate),
    endDate: formatDateOnly(s.endDate),
    createdAt: s.createdAt,
  };
}

/** Configured semesters (spec §10, §19). Small enough to live in one file. */
@Injectable()
export class SemestersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly audit: AuditService,
  ) {}

  async list() {
    const rows = await this.prisma.semester.findMany({
      orderBy: { startDate: 'asc' },
    });
    return rows.map(toSemesterView);
  }

  async findOrFail(id: string): Promise<Semester> {
    const s = await this.prisma.semester.findUnique({ where: { id } });
    if (!s) throw new BadRequestException('semesterId does not exist');
    return s;
  }

  async create(
    dto: CreateSemesterDto,
    actor: { user: AuthUser; ip: string | null },
  ) {
    if (dto.endDate < dto.startDate) {
      throw new BadRequestException('endDate must be on or after startDate');
    }
    const start = parseDateOnly(dto.startDate);
    const end = parseDateOnly(dto.endDate);
    const overlapping = await this.prisma.semester.findFirst({
      where: { startDate: { lte: end }, endDate: { gte: start } },
    });
    if (overlapping) {
      throw new ConflictException(
        `These dates overlap with "${overlapping.label}"`,
      );
    }
    if (
      await this.prisma.semester.findUnique({ where: { label: dto.label } })
    ) {
      throw new ConflictException(
        `A semester called "${dto.label}" already exists`,
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const s = await tx.semester.create({
        data: { label: dto.label, startDate: start, endDate: end },
      });
      const view = toSemesterView(s);
      await this.audit.record(
        {
          actorUserId: actor.user.id,
          action: 'semester.created',
          entityType: 'Semester',
          entityId: s.id,
          after: { ...view, createdAt: view.createdAt.toISOString() },
          ipAddress: actor.ip,
        },
        tx,
      );
      return view;
    });
  }
}

@Controller('semesters')
@AuditedInService()
export class SemestersController {
  constructor(private readonly semesters: SemestersService) {}

  @Get()
  list() {
    return this.semesters.list();
  }

  /** Semester dates are configuration: VP Finance only. */
  @Post()
  @Roles(Role.VP_FINANCE)
  create(
    @Body() dto: CreateSemesterDto,
    @CurrentUser() user: AuthUser,
    @Ip() ip: string,
  ) {
    return this.semesters.create(dto, { user, ip });
  }
}

@Module({
  controllers: [SemestersController],
  providers: [SemestersService],
  exports: [SemestersService],
})
export class SemestersModule {}
