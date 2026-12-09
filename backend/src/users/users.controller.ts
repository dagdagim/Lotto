import { Body, Controller, Delete, Get, HttpCode, Patch } from '@nestjs/common';
import { CurrentUser } from '@nestjs/authentication';
import { z } from 'zod';
import { CustomerOnly } from '../auth/guards.js';
import type { Principal } from '../auth/principal.js';
import { UsersService } from './users.service.js';

export const updateMeSchema = z
  .object({
    fullName: z.string().trim().min(2).max(80),
    city: z.string().trim().min(2).max(60),
    email: z.email().trim().toLowerCase(),
    winnerPublicConsent: z.boolean(),
    notificationPreferences: z
      .object({
        bidStatusAlerts: z.boolean(),
        closingSoonAlerts: z.boolean(),
        winnerAnnouncements: z.boolean(),
        paymentAndDelivery: z.boolean(),
      })
      .partial(),
  })
  .partial();

@CustomerOnly()
@Controller('users/me')
export class UsersController {
  constructor(private readonly users: UsersService) {}

  @Get()
  me(@CurrentUser() me: Principal) {
    return this.users.getMe(me.id);
  }

  @Patch()
  update(@CurrentUser() me: Principal, @Body({ schema: updateMeSchema }) body: z.infer<typeof updateMeSchema>) {
    return this.users.updateMe(me.id, body);
  }

  @Delete()
  @HttpCode(204)
  async remove(@CurrentUser() me: Principal) {
    await this.users.deleteMe(me.id);
  }
}
