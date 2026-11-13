import { Module } from '@nestjs/common';
import { LedgerModule } from '../ledger/ledger.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { NationalCommitteeController } from './national-committee.controller';
import { NationalCommitteeService } from './national-committee.service';
import { NcApprovals } from './nc-approvals';

@Module({
  imports: [LedgerModule, TreasuryModule],
  controllers: [NationalCommitteeController],
  providers: [NationalCommitteeService, NcApprovals],
  exports: [NationalCommitteeService],
})
export class NationalCommitteeModule {}
