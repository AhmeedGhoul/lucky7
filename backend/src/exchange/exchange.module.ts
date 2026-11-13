import { Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ScheduleModule } from '@nestjs/schedule';
import { LedgerModule } from '../ledger/ledger.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { ExchangeApprovals } from './exchange-approvals';
import { ExchangePaymentsService } from './exchange-payments.service';
import { GisClient } from './gis.client';
import { ExchangeSyncScheduler } from './exchange-sync.scheduler';
import { ExchangeSyncService } from './exchange-sync.service';
import { ExchangeController } from './exchange.controller';
import { ExchangeService } from './exchange.service';
import { GIS_CLIENT } from './exchange.tokens';

/** Builds the GIS client from config; null when the EXPA_* settings are missing. */
export function gisClientFromConfig(config: ConfigService): GisClient | null {
  const url = config.get<string>('EXPA_API_URL');
  const token = config.get<string>('EXPA_API_TOKEN');
  const lcId = config.get<number>('EXPA_LC_ID');
  if (!url || !token || !lcId) return null;
  return new GisClient({
    url,
    token,
    lcId: Number(lcId),
    timeoutMs: config.get<number>('EXPA_TIMEOUT_MS', 60000),
  });
}

@Module({
  imports: [ScheduleModule.forRoot(), LedgerModule, TreasuryModule],
  controllers: [ExchangeController],
  providers: [
    ExchangeService,
    ExchangePaymentsService,
    ExchangeApprovals,
    ExchangeSyncService,
    ExchangeSyncScheduler,
    {
      provide: GIS_CLIENT,
      inject: [ConfigService],
      useFactory: gisClientFromConfig,
    },
  ],
  exports: [ExchangeSyncService],
})
export class ExchangeModule {}
