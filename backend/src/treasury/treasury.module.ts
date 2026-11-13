import { Module } from '@nestjs/common';
import { LedgerModule } from '../ledger/ledger.module';
import { PeopleModule } from '../people/people.module';
import { ReconciliationController } from './reconciliation.controller';
import { ReconciliationService } from './reconciliation.service';
import { TreasuryApprovals } from './treasury-approvals';
import { TreasuryGuard } from './treasury-guard';
import { TreasuryController } from './treasury.controller';
import { TreasuryService } from './treasury.service';

@Module({
  imports: [LedgerModule, PeopleModule],
  controllers: [TreasuryController, ReconciliationController],
  providers: [
    TreasuryService,
    ReconciliationService,
    TreasuryGuard,
    TreasuryApprovals,
  ],
  // The transaction book uses the same guard, so both paths apply identical balance rules.
  exports: [TreasuryGuard, TreasuryService],
})
export class TreasuryModule {}
