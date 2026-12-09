import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { LifecycleController } from './lifecycle.controller.js';
import { LifecycleService } from './lifecycle.service.js';
import { WakeupScheduler } from './wakeup-scheduler.js';

@Module({
  imports: [NotificationsModule],
  controllers: [LifecycleController],
  providers: [LifecycleService, WakeupScheduler],
  exports: [LifecycleService],
})
export class LifecycleModule {}
