import { Injectable } from '@nestjs/common';
import { ThrottlerGuard } from '@nestjs/throttler';
import type { Request } from 'express';

/**
 * Limits login attempts per (IP + email) instead of per IP only.
 * LC members often share one Wi-Fi (one public IP): an IP-only limit would let one person's
 * typos lock everyone out, while still allowing slow guessing of one account from many IPs.
 */
@Injectable()
export class LoginThrottlerGuard extends ThrottlerGuard {
  protected getTracker(req: Request): Promise<string> {
    const body = req.body as { email?: unknown } | undefined;
    const email =
      typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
    return Promise.resolve(`${req.ip ?? 'unknown'}:${email}`);
  }
}
