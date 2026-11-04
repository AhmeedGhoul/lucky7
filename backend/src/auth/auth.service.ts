import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { User } from '@prisma/client';
import { AuditService } from '../audit/audit.service';
import { PrismaService } from '../prisma/prisma.service';
import { PublicUser, toPublicUser } from '../users/public-user';
import type { AccessTokenPayload } from './auth.types';
import { PasswordService } from './password.service';
import { RefreshTokenService } from './refresh-token.service';

export interface TokenPair {
  accessToken: string;
  /** Access token lifetime in seconds. */
  expiresIn: number;
  refreshToken: string;
}

export interface LoginResult extends TokenPair {
  user: PublicUser;
}

const INVALID_LOGIN = 'Invalid email or password';

/** Login, refresh and logout. Writes its own audit rows (including failed logins). */
@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly passwords: PasswordService,
    private readonly refreshTokens: RefreshTokenService,
    private readonly audit: AuditService,
  ) {}

  async login(
    email: string,
    password: string,
    ip: string | null,
  ): Promise<LoginResult> {
    const user = await this.prisma.user.findUnique({ where: { email } });
    // Always run bcrypt, even for unknown emails, so timing doesn't reveal which emails exist.
    const passwordOk = await this.passwords.verify(
      password,
      user?.passwordHash,
    );

    if (!user || !passwordOk || !user.isActive) {
      await this.audit.record({
        actorUserId: null,
        action: 'auth.login_failed',
        entityType: 'User',
        entityId: user?.id ?? null,
        after: {
          email,
          reason: !user || !passwordOk ? 'bad_credentials' : 'inactive',
        },
        ipAddress: ip,
      });
      // Same message in every case: never say whether the email exists.
      throw new UnauthorizedException(INVALID_LOGIN);
    }

    const { token: refreshToken } = await this.refreshTokens.issue(user.id);
    await this.audit.record({
      actorUserId: user.id,
      action: 'auth.login',
      entityType: 'User',
      entityId: user.id,
      ipAddress: ip,
    });
    return {
      ...(await this.accessTokenFor(user)),
      refreshToken,
      user: toPublicUser(user),
    };
  }

  async refresh(presented: string, ip: string | null): Promise<TokenPair> {
    const { userId, refreshToken } = await this.refreshTokens.rotate(presented);
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
    });
    await this.audit.record({
      actorUserId: user.id,
      action: 'auth.refresh',
      entityType: 'User',
      entityId: user.id,
      ipAddress: ip,
    });
    return { ...(await this.accessTokenFor(user)), refreshToken };
  }

  async logout(
    userId: string,
    presented: string,
    ip: string | null,
  ): Promise<void> {
    await this.refreshTokens.revokeByToken(presented, userId);
    await this.audit.record({
      actorUserId: userId,
      action: 'auth.logout',
      entityType: 'User',
      entityId: userId,
      ipAddress: ip,
    });
  }

  private async accessTokenFor(
    user: Pick<User, 'id' | 'role'>,
  ): Promise<{ accessToken: string; expiresIn: number }> {
    const payload: AccessTokenPayload = { sub: user.id, role: user.role };
    const expiresIn = this.config.get<number>('JWT_ACCESS_TTL', 900);
    const accessToken = await this.jwt.signAsync(payload, { expiresIn });
    return { accessToken, expiresIn };
  }
}
