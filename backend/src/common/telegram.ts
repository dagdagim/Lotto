import { Logger } from '@nestjs/common';

/** Never hold a member's request up for long: admin alerts are a courtesy. */
const TIMEOUT_MS = 5_000;
const logger = new Logger('TelegramAdminChat');

export const escapeHtml = (text: string) =>
  text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

/** True when TELEGRAM_BOT_TOKEN and TELEGRAM_ADMIN_CHAT_ID are set. */
export function adminChatEnabled(): boolean {
  return Boolean(
    process.env.TELEGRAM_BOT_TOKEN && process.env.TELEGRAM_ADMIN_CHAT_ID,
  );
}

/** A page of the admin web, e.g. adminWebUrl('/support?q=SUP-2026-3'). */
export function adminWebUrl(path: string): string {
  const base = (
    process.env.ADMIN_WEB_URL || 'https://natilottoadmin.pro.et'
  ).replace(/\/+$/, '');
  return `${base}${path}`;
}

/**
 * Posts an HTML message with one link button to the admins' Telegram chat.
 * Resolves when Telegram answered or gave up; never throws.
 */
export async function sendAdminMessage(
  html: string,
  button: { text: string; url: string },
  context: Record<string, unknown> = {},
): Promise<boolean> {
  if (!adminChatEnabled()) return false;
  try {
    const response = await fetch(
      `https://api.telegram.org/bot${process.env.TELEGRAM_BOT_TOKEN}/sendMessage`,
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          chat_id: process.env.TELEGRAM_ADMIN_CHAT_ID,
          text: html,
          parse_mode: 'HTML',
          reply_markup: { inline_keyboard: [[button]] },
          link_preview_options: { is_disabled: true },
        }),
        signal: AbortSignal.timeout(TIMEOUT_MS),
      },
    );
    if (!response.ok) {
      // The token is part of the URL: log only Telegram's reason.
      const detail = (await response.text().catch(() => '')).slice(0, 300);
      logger.warn('Telegram admin message was refused', {
        status: response.status,
        detail,
        ...context,
      });
      return false;
    }
    return true;
  } catch (error) {
    logger.warn('Telegram admin message failed', {
      reason: error instanceof Error ? error.name : 'unknown',
      ...context,
    });
    return false;
  }
}
