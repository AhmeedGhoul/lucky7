import { ExecutionContext, Injectable, SetMetadata } from '@nestjs/common';
import { ThrottlerGuard } from '@nestjs/throttler';

const OWN_THROTTLER_KEY = 'ownThrottler';

/**
 * Marks a route that has its own throttler guard (e.g. login, limited per IP + email).
 * The global per-IP guard then skips it, so its @Throttle() limit is not also applied per IP
 * (LC members share one Wi-Fi: a per-IP login limit would lock everyone out).
 */
export const OwnThrottler = () => SetMetadata(OWN_THROTTLER_KEY, true);

/** Global rate limit for every route, per client IP (see TRUST_PROXY for proxies). */
@Injectable()
export class ApiThrottlerGuard extends ThrottlerGuard {
  protected shouldSkip(context: ExecutionContext): Promise<boolean> {
    const own = this.reflector.getAllAndOverride<boolean>(OWN_THROTTLER_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    return Promise.resolve(own === true);
  }
}
