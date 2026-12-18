import { Injectable } from '@nestjs/common';
import {
  adminChatEnabled,
  adminWebUrl,
  escapeHtml,
  sendAdminMessage,
} from '../common/telegram.js';

const CATEGORY_LABELS: Record<string, string> = {
  payment_issue: 'Payment',
  ticket_or_bid_issue: 'Ticket / bid',
  winner_or_delivery: 'Winner & delivery',
  account_verification: 'Account',
};
/** Long messages are cut; the full text is in the admin. */
const MAX_BODY = 700;

export type SupportAlert = {
  kind: 'new_ticket' | 'member_reply';
  code: string;
  subject: string;
  category: string;
  body: string;
  memberName: string | null;
  memberPhone: string | null;
};

const clip = (text: string) =>
  text.length > MAX_BODY ? `${text.slice(0, MAX_BODY - 1)}…` : text;

/**
 * Tells the admins' Telegram chat about a new support request or a member's
 * answer in one, with a button to the conversation in the admin.
 */
@Injectable()
export class SupportAlerts {
  get enabled(): boolean {
    return adminChatEnabled();
  }

  message(alert: SupportAlert): string {
    const who =
      [alert.memberName, alert.memberPhone].filter(Boolean).join(' · ') ||
      'A member';
    const heading =
      alert.kind === 'new_ticket'
        ? `<b>🆘 New support request ${escapeHtml(alert.code)}</b>`
        : `<b>💬 Member replied on ${escapeHtml(alert.code)}</b>`;
    return [
      heading,
      escapeHtml(who),
      `${CATEGORY_LABELS[alert.category] ?? escapeHtml(alert.category)} · <i>${escapeHtml(alert.subject)}</i>`,
      '',
      escapeHtml(clip(alert.body)),
    ].join('\n');
  }

  send(alert: SupportAlert): Promise<boolean> {
    return sendAdminMessage(
      this.message(alert),
      {
        text: 'Open conversation',
        url: adminWebUrl(`/support?q=${encodeURIComponent(alert.code)}`),
      },
      { ticket: alert.code },
    );
  }
}
