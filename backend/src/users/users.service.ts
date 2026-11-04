import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PasswordService } from '../auth/password.service';
import { PrismaService } from '../prisma/prisma.service';
import { CreateUserDto, UpdateUserDto } from './dto/users.dto';
import { PublicUser, toPublicUser } from './public-user';

@Injectable()
export class UsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly passwords: PasswordService,
  ) {}

  async list(): Promise<PublicUser[]> {
    const users = await this.prisma.user.findMany({
      orderBy: { fullName: 'asc' },
    });
    return users.map(toPublicUser);
  }

  async create(dto: CreateUserDto): Promise<PublicUser> {
    try {
      const user = await this.prisma.user.create({
        data: {
          email: dto.email,
          fullName: dto.fullName,
          role: dto.role,
          passwordHash: await this.passwords.hash(dto.password),
        },
      });
      return toPublicUser(user);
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

  async update(
    id: string,
    dto: UpdateUserDto,
    actorId: string,
  ): Promise<PublicUser> {
    // Stops a VP from locking themselves (and possibly the whole LC) out.
    if (id === actorId && (dto.role !== undefined || dto.isActive === false)) {
      throw new BadRequestException(
        'You cannot change your own role or deactivate yourself',
      );
    }
    const existing = await this.prisma.user.findUnique({ where: { id } });
    if (!existing) throw new NotFoundException('User not found');

    const user = await this.prisma.user.update({ where: { id }, data: dto });
    if (dto.isActive === false) {
      // A deactivated user must not be able to refresh their session either.
      await this.prisma.refreshToken.updateMany({
        where: { userId: id, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }
    return toPublicUser(user);
  }
}
