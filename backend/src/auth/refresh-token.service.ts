import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Prisma } from '@prisma/client';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';

/** 64 random bytes = 512 bits: impossible to guess, so a fast SHA-256 hash is enough to store it. */
const TOKEN_BYTES = 64;

export function hashRefreshToken(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

export interface RotationResult {
  userId: string;
  refreshToken: string;
}

/**
 * Refresh tokens:
 * - opaque random strings; only their SHA-256 hash is stored;
 * - rotated on every use (the old one is revoked, a new one is issued in the same family);
 * - presenting an already-revoked token = probable theft -> the whole family is revoked.
 */
@Injectable()
export class RefreshTokenService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {}

  /** Starts a new family (a new login) or continues one (a rotation). Returns the plain token. */
  async issue(
    userId: string,
    familyId: string = randomUUID(),
    tx: Prisma.TransactionClient = this.prisma,
  ): Promise<{ id: string; token: string }> {
    const token = randomBytes(TOKEN_BYTES).toString('base64url');
    const ttlDays = this.config.get<number>('REFRESH_TOKEN_TTL_DAYS', 30);
    const row = await tx.refreshToken.create({
      data: {
        userId,
        familyId,
        tokenHash: hashRefreshToken(token),
        expiresAt: new Date(Date.now() + ttlDays * 24 * 60 * 60 * 1000),
      },
    });
    return { id: row.id, token };
  }

  async rotate(presented: string): Promise<RotationResult> {
    const current = await this.prisma.refreshToken.findUnique({
      where: { tokenHash: hashRefreshToken(presented) },
      include: { user: { select: { isActive: true } } },
    });
    if (!current) throw invalid();

    if (current.revokedAt) {
      // Reuse of a revoked token: someone may have stolen it. Kill every token of this login.
      await this.revokeFamily(current.familyId);
      throw invalid();
    }
    if (current.expiresAt <= new Date() || !current.user.isActive)
      throw invalid();

    return this.prisma.$transaction(async (tx) => {
      // Conditional update: if two requests race with the same token, only one wins.
      const { count } = await tx.refreshToken.updateMany({
        where: { id: current.id, revokedAt: null },
        data: { revokedAt: new Date() },
      });
      if (count === 0) throw invalid();

      const next = await this.issue(current.userId, current.familyId, tx);
      await tx.refreshToken.update({
        where: { id: current.id },
        data: { replacedById: next.id },
      });
      return { userId: current.userId, refreshToken: next.token };
    });
  }

  /** Logout: revokes every token of the login this token belongs to. Returns the owner's id. */
  async revokeByToken(
    presented: string,
    expectedUserId: string,
  ): Promise<void> {
    const row = await this.prisma.refreshToken.findUnique({
      where: { tokenHash: hashRefreshToken(presented) },
    });
    if (!row || row.userId !== expectedUserId) throw invalid();
    await this.revokeFamily(row.familyId);
  }

  private async revokeFamily(familyId: string): Promise<void> {
    await this.prisma.refreshToken.updateMany({
      where: { familyId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
  }
}

function invalid(): UnauthorizedException {
  return new UnauthorizedException('Invalid or expired refresh token');
}
