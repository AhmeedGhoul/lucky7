import { Module } from '@nestjs/common';
import { LedgerModule } from '../ledger/ledger.module';
import { PeopleController } from './people.controller';
import { PeopleService } from './people.service';
import { PersonStatementService } from './person-statement.service';

@Module({
  imports: [LedgerModule],
  controllers: [PeopleController],
  providers: [PeopleService, PersonStatementService],
  // Treasury uses the same statement logic for its member-balances endpoint.
  exports: [PersonStatementService],
})
export class PeopleModule {}
