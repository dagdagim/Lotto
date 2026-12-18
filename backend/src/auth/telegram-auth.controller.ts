import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { CurrentUser, Public } from '@nestjs/authentication';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service.js';
import {
  telegramInitDataSchema,
  type TelegramInitData,
} from './auth.schemas.js';
import { CustomerOnly } from './guards.js';
import type { Principal } from './principal.js';

/** Sign-in inside the Telegram Mini App. */
@Controller('auth/telegram')
export class TelegramAuthController {
  constructor(private readonly auth: AuthService) {}

  /** Opens a session for the member linked to this Telegram account. */
  @Public()
  @Post()
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  signIn(@Body({ schema: telegramInitDataSchema }) body: TelegramInitData) {
    return this.auth.telegramSignIn(body.initData);
  }

  @CustomerOnly()
  @Post('link')
  @HttpCode(200)
  link(
    @CurrentUser() me: Principal,
    @Body({ schema: telegramInitDataSchema }) body: TelegramInitData,
  ) {
    return this.auth.linkTelegram(me.id, body.initData);
  }

  @CustomerOnly()
  @Post('unlink')
  @HttpCode(200)
  unlink(@CurrentUser() me: Principal) {
    return this.auth.unlinkTelegram(me.id);
  }
}
