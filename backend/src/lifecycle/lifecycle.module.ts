import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { LifecycleService } from './lifecycle.service.js';

@Module({
  imports: [NotificationsModule],
  providers: [LifecycleService],
  exports: [LifecycleService],
})
export class LifecycleModule {}
