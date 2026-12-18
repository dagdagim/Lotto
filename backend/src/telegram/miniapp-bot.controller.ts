import {
  Body,
  Controller,
  Headers,
  HttpCode,
  Logger,
  Post,
} from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { SkipThrottle } from '@nestjs/throttler';
import { timingSafeEqual } from 'node:crypto';

/** Where the Mini App opens: the Flutter web app. */
export const miniAppUrl = () =>
  process.env.TELEGRAM_MINIAPP_URL || 'https://nati-lotto.vercel.app/';

type Update = {
  message?: { chat?: { id?: number; type?: string }; text?: string };
};

const WELCOME = [
  '<b>Welcome to Nati Lotto 🎟</b>',
  '',
  'Pick a prize, choose your bid between 0.01 and 99.99 ETB, and win it if yours is the lowest bid nobody else chose.',
  '',
  'Tap <b>Open Nati Lotto</b> to play right here in Telegram.',
].join('\n');

/**
 * The player bot's webhook. Telegram sends each update with the secret given
 * to setWebhook (scripts/telegram-miniapp-setup.mjs); others are ignored.
 * The only reply is to /start: a button that opens the Mini App.
 */
@Public()
@SkipThrottle()
@Controller('telegram')
export class MiniAppBotController {
  private readonly logger = new Logger(MiniAppBotController.name);

  @Post('webhook')
  @HttpCode(200)
  async webhook(
    @Headers('x-telegram-bot-api-secret-token') secret: string | undefined,
    @Body() update: Update,
  ) {
    const expected = process.env.TELEGRAM_MINIAPP_WEBHOOK_SECRET;
    const token = process.env.TELEGRAM_MINIAPP_BOT_TOKEN;
    const given = Buffer.from(secret ?? '');
    if (
      !expected ||
      !token ||
      given.length !== expected.length ||
      !timingSafeEqual(given, Buffer.from(expected))
    ) {
      return { ok: true }; // never tell a stranger whether the secret was close
    }
    const chatId = update.message?.chat?.id;
    const text = update.message?.text ?? '';
    if (
      !chatId ||
      update.message?.chat?.type !== 'private' ||
      !text.startsWith('/start')
    )
      return { ok: true };

    try {
      const response = await fetch(
        `https://api.telegram.org/bot${token}/sendMessage`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            chat_id: chatId,
            text: WELCOME,
            parse_mode: 'HTML',
            reply_markup: {
              inline_keyboard: [
                [{ text: '🎟 Open Nati Lotto', web_app: { url: miniAppUrl() } }],
              ],
            },
          }),
          signal: AbortSignal.timeout(5_000),
        },
      );
      if (!response.ok)
        this.logger.warn('Mini App welcome was refused', {
          status: response.status,
        });
    } catch (error) {
      this.logger.warn('Mini App welcome failed', {
        reason: error instanceof Error ? error.name : 'unknown',
      });
    }
    return { ok: true };
  }
}
