import { Controller, Get, Module } from '@nestjs/common';
import type { AuthUser } from '../auth/auth.types';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { BudgetModule } from '../budget/budget.module';
import { NationalCommitteeModule } from '../national-committee/national-committee.module';
import { SyncConflictsModule } from '../sync-conflicts/sync-conflicts.module';
import { TodosModule } from '../todos/todos.module';
import { TreasuryModule } from '../treasury/treasury.module';
import { NotificationsService } from './notifications.service';

/** Spec §14.3: in-app notifications for the logged-in user. Read-only, every role. */
@Controller('notifications')
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get()
  list(@CurrentUser() user: AuthUser) {
    return this.notifications.list(user);
  }
}

@Module({
  imports: [
    NationalCommitteeModule,
    TodosModule,
    TreasuryModule,
    BudgetModule,
    SyncConflictsModule,
  ],
  controllers: [NotificationsController],
  providers: [NotificationsService],
})
export class NotificationsModule {}
