import { Body, Controller, Delete, Get, HttpCode, Param, Patch, Post } from '@nestjs/common';
import { CurrentUser } from '@nestjs/authentication';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { NotificationsService } from './notifications.service.js';

const deviceSchema = z.object({
  token: z.string().trim().min(10).max(4096),
  platform: z.enum(['android', 'ios', 'web', 'unknown']).default('unknown'),
});

const tokenSchema = z.object({ token: z.string().trim().min(10).max(4096) });

@CustomerOnly()
@Controller()
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

  @Get('notifications')
  list(@CurrentUser() me: Principal) {
    return this.notifications.listForUser(me.id);
  }

  @Post('notifications/read-all')
  @HttpCode(200)
  readAll(@CurrentUser() me: Principal) {
    return this.notifications.markAllRead(me.id);
  }

  @Patch('notifications/:id/read')
  read(@CurrentUser() me: Principal, @Param('id') id: string) {
    return this.notifications.markRead(me.id, id);
  }

  @Post('devices/fcm-token')
  @HttpCode(200)
  registerDevice(@CurrentUser() me: Principal, @Body({ schema: deviceSchema }) body: z.infer<typeof deviceSchema>) {
    return this.notifications.registerDevice(me.id, body.token, body.platform);
  }

  /** Called on sign-out so the phone stops receiving this member's pushes. */
  @Delete('devices/fcm-token')
  @HttpCode(200)
  unregisterDevice(@CurrentUser() me: Principal, @Body({ schema: tokenSchema }) body: z.infer<typeof tokenSchema>) {
    return this.notifications.unregisterDevice(me.id, body.token);
  }
}
