import { Module } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { FcmClient } from './fcm.client.js';
import { NotificationsController } from './notifications.controller.js';
import { NotificationsService } from './notifications.service.js';
import { PushDispatchInterceptor } from './push-dispatch.interceptor.js';
import { PushDispatcher } from './push-dispatcher.js';

@Module({
  controllers: [NotificationsController],
  providers: [
    NotificationsService,
    FcmClient,
    PushDispatcher,
    { provide: APP_INTERCEPTOR, useClass: PushDispatchInterceptor },
  ],
  exports: [NotificationsService, PushDispatcher],
})
export class NotificationsModule {}
