import { Module } from '@nestjs/common';
import { LedgerModule } from '../ledger/ledger.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { TransactionsController } from './transactions.controller';
import { TransactionsService } from './transactions.service';

@Module({
  imports: [LedgerModule, TreasuryModule],
  controllers: [TransactionsController],
  providers: [TransactionsService],
})
export class TransactionsModule {}
