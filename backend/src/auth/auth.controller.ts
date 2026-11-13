import { ViewerCanWrite } from './decorators/roles.decorator';
import {
  Body,
  Controller,
  Get,
  HttpCode,
  HttpStatus,
  Ip,
  Post,
  UseGuards,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { AuditedInService } from '../audit/audit.decorator';
import { PrismaService } from '../prisma/prisma.service';
import { PublicUser, toPublicUser } from '../users/public-user';
import { AuthService, LoginResult, TokenPair } from './auth.service';
import type { AuthUser } from './auth.types';
import { CurrentUser } from './decorators/current-user.decorator';
import { Public } from './decorators/public.decorator';
import { LoginDto, RefreshTokenDto } from './dto/auth.dto';
import { OwnThrottler } from './guards/api-throttler.guard';
import { LoginThrottlerGuard } from './guards/login-throttler.guard';

/** Login attempts allowed per (IP + email) per minute. */
export const LOGIN_ATTEMPTS_PER_MINUTE = 5;

/** Refresh calls allowed per IP per minute (env REFRESH_LIMIT, read at request time). */
export const refreshLimit = (): number =>
  Number(process.env.REFRESH_LIMIT ?? 10);

@Controller('auth')
@AuditedInService() // AuthService writes its own audit rows (incl. failed logins)
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly prisma: PrismaService,
  ) {}

  @Public()
  @Post('login')
  @HttpCode(HttpStatus.OK)
  @OwnThrottler()
  @UseGuards(LoginThrottlerGuard)
  @Throttle({ default: { limit: LOGIN_ATTEMPTS_PER_MINUTE, ttl: 60_000 } })
  login(@Body() dto: LoginDto, @Ip() ip: string): Promise<LoginResult> {
    return this.auth.login(dto.email, dto.password, ip);
  }

  @Public()
  @Post('refresh')
  @Throttle({ default: { limit: refreshLimit, ttl: 60_000 } })
  @HttpCode(HttpStatus.OK)
  refresh(@Body() dto: RefreshTokenDto, @Ip() ip: string): Promise<TokenPair> {
    return this.auth.refresh(dto.refreshToken, ip);
  }

  @ViewerCanWrite()
  @Post('logout')
  @HttpCode(HttpStatus.NO_CONTENT)
  logout(
    @CurrentUser() user: AuthUser,
    @Body() dto: RefreshTokenDto,
    @Ip() ip: string,
  ): Promise<void> {
    return this.auth.logout(user.id, dto.refreshToken, ip);
  }

  @Get('me')
  async me(@CurrentUser() user: AuthUser): Promise<PublicUser> {
    return toPublicUser(
      await this.prisma.user.findUniqueOrThrow({ where: { id: user.id } }),
    );
  }
}
