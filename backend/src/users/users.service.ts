import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { redact } from '../audit/redact';
import { PasswordService } from '../auth/password.service';
import { PrismaService } from '../prisma/prisma.service';
import { CreateUserDto, UpdateUserDto } from './dto/users.dto';
import { PublicUser, toPublicUser } from './public-user';

const ENTITY = 'User';

/** Who is making the change, for the audit row. */
export interface Actor {
  id: string;
  ip: string | null;
}

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly passwords: PasswordService,
    private readonly audit: AuditService,
  ) {}

  async list(): Promise<PublicUser[]> {
    const users = await this.prisma.user.findMany({
      orderBy: { fullName: 'asc' },
    });
    return users.map(toPublicUser);
  }

  /** Creates the user and its audit row in one DB transaction. */
  async create(dto: CreateUserDto, actor: Actor): Promise<PublicUser> {
    const passwordHash = await this.passwords.hash(dto.password);
    try {
      return await this.prisma.$transaction(async (tx) => {
        const user = toPublicUser(
          await tx.user.create({
            data: {
              email: dto.email,
              fullName: dto.fullName,
              role: dto.role,
              passwordHash,
            },
          }),
        );
        await this.audit.record(
          {
            actorUserId: actor.id,
            action: 'user.created',
            entityType: ENTITY,
            entityId: user.id,
            ipAddress: actor.ip,
            after: redact(user),
          },
          tx,
        );
        return user;
      });
    } catch (e) {
      if (
        e instanceof Prisma.PrismaClientKnownRequestError &&
        e.code === 'P2002'
      ) {
        throw new ConflictException('A user with this email already exists');
      }
      throw e;
    }
  }

  /**
   * Updates the user, revokes their sessions when deactivated, and writes the audit row —
   * all in one DB transaction, so none of them can be saved without the others.
   */
  async update(
    id: string,
    dto: UpdateUserDto,
    actor: Actor,
  ): Promise<PublicUser> {
    // Stops a VP from locking themselves (and possibly the whole LC) out.
    if (id === actor.id && (dto.role !== undefined || dto.isActive === false)) {
      throw new BadRequestException(
        'You cannot change your own role or deactivate yourself',
      );
    }
    return this.prisma.$transaction(async (tx) => {
      const existing = await tx.user.findUnique({ where: { id } });
      if (!existing) throw new NotFoundException('User not found');

      const user = toPublicUser(
        await tx.user.update({ where: { id }, data: dto }),
      );
      if (dto.isActive === false) {
        // A deactivated user must not be able to refresh their session either.
        await tx.refreshToken.updateMany({
          where: { userId: id, revokedAt: null },
          data: { revokedAt: new Date() },
        });
      }
      await this.audit.record(
        {
          actorUserId: actor.id,
          action: 'user.updated',
          entityType: ENTITY,
          entityId: id,
          ipAddress: actor.ip,
          before: redact(toPublicUser(existing)),
          after: redact(user),
        },
        tx,
      );
      return user;
    });
  }
}
