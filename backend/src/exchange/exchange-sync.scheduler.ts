import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { SchedulerRegistry } from '@nestjs/schedule';
import { ExchangeSyncTrigger } from '@prisma/client';
import { CronJob } from 'cron';
import { LC_TIMEZONE } from '../common/dates';
import { ExchangeSyncService } from './exchange-sync.service';

export const EXCHANGE_SYNC_JOB = 'exchange-sync';
/** Hourly, at minute 5 (A18). */
export const EXCHANGE_SYNC_CRON = '0 5 * * * *';

/** Registers the hourly sync job, only when EXCHANGE_SYNC_ENABLED=true. */
@Injectable()
export class ExchangeSyncScheduler implements OnModuleInit {
  private readonly logger = new Logger(ExchangeSyncScheduler.name);

  constructor(
    private readonly config: ConfigService,
    private readonly registry: SchedulerRegistry,
    private readonly sync: ExchangeSyncService,
  ) {}

  onModuleInit(): void {
    if (this.config.get<boolean>('EXCHANGE_SYNC_ENABLED') !== true) return;
    const job = CronJob.from({
      cronTime: EXCHANGE_SYNC_CRON,
      timeZone: LC_TIMEZONE,
      onTick: () => void this.tick(),
    });
    this.registry.addCronJob(EXCHANGE_SYNC_JOB, job);
    job.start();
    this.logger.log('Hourly GIS exchange sync is on');
  }

  async tick(): Promise<void> {
    const runs = await this.sync.runAll(ExchangeSyncTrigger.CRON);
    // V35: the OGX forecast (accepted, not yet approved) follows GIS too.
    try {
      const a = await this.sync.refreshAccepted(null);
      this.logger.log(
        `Accepted forecast: ${a.accepted} accepted, ${a.left} left`,
      );
    } catch (e) {
      this.logger.error(`Accepted forecast refresh failed: ${String(e)}`);
    }
    for (const r of runs)
      this.logger.log(
        `Exchange sync ${r.stream}: ${r.status}, fetched ${r.fetched}, new ${r.inserted}, updated ${r.updated}`,
      );
  }
}
