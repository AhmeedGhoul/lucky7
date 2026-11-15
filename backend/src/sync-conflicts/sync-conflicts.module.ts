import { Module } from '@nestjs/common';
import { SyncConflictsController } from './sync-conflicts.controller';
import { SyncConflictsService } from './sync-conflicts.service';

/** V31: offline edit conflicts. Exported for the notifications (VP: open conflicts). */
@Module({
  controllers: [SyncConflictsController],
  providers: [SyncConflictsService],
  exports: [SyncConflictsService],
})
export class SyncConflictsModule {}
