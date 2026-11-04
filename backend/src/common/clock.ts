import { Global, Injectable, Module } from '@nestjs/common';

/**
 * The current time, as an injectable service.
 * Code asks the Clock instead of calling `new Date()`, so tests can freeze time
 * (e.g. to check that "today" and "this week" are computed correctly).
 */
@Injectable()
export class Clock {
  now(): Date {
    return new Date();
  }
}

@Global()
@Module({ providers: [Clock], exports: [Clock] })
export class ClockModule {}
