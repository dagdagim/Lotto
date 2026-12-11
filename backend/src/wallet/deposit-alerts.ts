import { Injectable, Logger } from '@nestjs/common';
import type { Screenshot } from './wallet.service.js';

export type DepositAlert = {
  depositId: string;
  channel: 'telebirr' | 'cbe';
  amountEtb: number;
  transactionId: string | null;
  memberName: string | null;
  memberPhone: string | null;
  screenshot?: Screenshot;
};

const CHANNEL_LABELS = { telebirr: 'Telebirr', cbe: 'CBE' } as const;
/** Never hold the member's request up for long: the alert is a courtesy. */
const TIMEOUT_MS = 5_000;
const TELEGRAM_PHOTO_LIMIT = 10 * 1024 * 1024;

const escapeHtml = (text: string) =>
  text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

/**
 * Tells the admins about a new wallet deposit in a Telegram chat, with the
 * screenshot when there is one. Configured by TELEGRAM_BOT_TOKEN and
 * TELEGRAM_ADMIN_CHAT_ID (a person, group or channel the bot can post to);
 * without them it does nothing. Failures are logged and never reach the member.
 */
@Injectable()
export class DepositAlerts {
  private readonly logger = new Logger(DepositAlerts.name);

  get enabled(): boolean {
    return Boolean(
      process.env.TELEGRAM_BOT_TOKEN && process.env.TELEGRAM_ADMIN_CHAT_ID,
    );
  }

  /** The admin page that lists pending deposits. */
  private reviewUrl(): string {
    const base = (
      process.env.ADMIN_WEB_URL || 'https://natilottoadmin.pro.et'
    ).replace(/\/+$/, '');
    return `${base}/deposits?status=pending`;
  }

  caption(alert: DepositAlert): string {
    const amount = alert.amountEtb.toLocaleString('en-US', {
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    });
    const who =
      [alert.memberName, alert.memberPhone].filter(Boolean).join(' · ') ||
      'A member';
    const lines = [
      `<b>💰 New wallet deposit: ${amount} ETB</b>`,
      `${escapeHtml(who)}`,
      `Via ${CHANNEL_LABELS[alert.channel]}`,
      alert.transactionId
        ? `Transaction ID: <code>${escapeHtml(alert.transactionId)}</code>`
        : 'No transaction ID (screenshot only)',
      `Ref: ${escapeHtml(alert.depositId)}`,
      '',
      'Check the money arrived, then approve or reject it in the admin.',
    ];
    return lines.join('\n');
  }

  /** Resolves when Telegram answered or gave up; never throws. */
  async send(alert: DepositAlert): Promise<boolean> {
    if (!this.enabled) return false;
    const token = process.env.TELEGRAM_BOT_TOKEN!;
    const chatId = process.env.TELEGRAM_ADMIN_CHAT_ID!;
    const replyMarkup = JSON.stringify({
      inline_keyboard: [[{ text: 'Review deposit', url: this.reviewUrl() }]],
    });
    const caption = this.caption(alert);
    const photo =
      alert.screenshot && alert.screenshot.data.length <= TELEGRAM_PHOTO_LIMIT
        ? alert.screenshot
        : undefined;

    let method: string;
    let body: FormData | string;
    let headers: Record<string, string> | undefined;
    if (photo) {
      method = 'sendPhoto';
      const form = new FormData();
      form.set('chat_id', chatId);
      form.set('caption', caption);
      form.set('parse_mode', 'HTML');
      form.set('reply_markup', replyMarkup);
      const ext = photo.mime.split('/')[1] ?? 'jpg';
      form.set(
        'photo',
        new Blob([new Uint8Array(photo.data)], { type: photo.mime }),
        `${alert.depositId}.${ext}`,
      );
      body = form;
    } else {
      method = 'sendMessage';
      headers = { 'Content-Type': 'application/json' };
      body = JSON.stringify({
        chat_id: chatId,
        text: caption,
        parse_mode: 'HTML',
        reply_markup: JSON.parse(replyMarkup),
        link_preview_options: { is_disabled: true },
      });
    }

    try {
      const response = await fetch(
        `https://api.telegram.org/bot${token}/${method}`,
        {
          method: 'POST',
          headers,
          body,
          signal: AbortSignal.timeout(TIMEOUT_MS),
        },
      );
      if (!response.ok) {
        const detail = (await response.text().catch(() => '')).slice(0, 300);
        // The token is part of the URL: log only the method and Telegram's reason.
        this.logger.warn('Telegram deposit alert was refused', {
          method,
          status: response.status,
          detail,
          depositId: alert.depositId,
        });
        return false;
      }
      return true;
    } catch (error) {
      this.logger.warn('Telegram deposit alert failed', {
        method,
        reason: error instanceof Error ? error.name : 'unknown',
        depositId: alert.depositId,
      });
      return false;
    }
  }
}
