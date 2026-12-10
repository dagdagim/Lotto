import { Injectable, Logger } from '@nestjs/common';

const SMS_ETHIOPIA_SEND_URL = 'https://smsethiopia.com/api/sms/send';
const SMS_HUB_SEND_URL = 'https://api.smshub.et/api/sms';

function isAcceptedSmsResponse(payload: unknown): boolean {
  return (
    typeof payload === 'object' &&
    payload !== null &&
    'sent' in payload &&
    payload.sent === true
  );
}

/**
 * The gateway's own explanation from an error body, e.g.
 * `{"error_message":"Insufficient balance"}` or `{"msisdn":"msisdn is mandatory"}`,
 * shortened for the log. Never contains the message text we sent.
 */
function gatewayReason(body: string): string {
  if (!body) return '';
  try {
    const parsed: unknown = JSON.parse(body);
    if (parsed && typeof parsed === 'object') {
      const record = parsed as Record<string, unknown>;
      const message = record.error_message ?? record.message ?? record.error;
      if (typeof message === 'string') {
        // SMSHub adds a machine-readable error_type ("insufficient_credits", "message_rejected", ...).
        const type = typeof record.error_type === 'string' ? `${record.error_type}: ` : '';
        return `${type}${message}`.slice(0, 300);
      }
      return Object.entries(record)
        .filter(([, value]) => typeof value === 'string')
        .map(([key, value]) => `${key}: ${String(value)}`)
        .join('; ')
        .slice(0, 300);
    }
  } catch {
    // Not JSON: fall through to the raw text.
  }
  return body.slice(0, 300);
}

/**
 * SMS and email delivery. `console` mode (development) writes messages to
 * the server log; `smshub` sends SMS through SMSHub (SMSHUB_API_KEY) and
 * `smsethiopia` through SMSEthiopia (SMS_API_KEY).
 */
@Injectable()
export class OutboundMessages {
  private readonly logger = new Logger('Outbound');

  get smsIsConsole(): boolean {
    return (process.env.SMS_MODE ?? 'console') === 'console';
  }

  async sendSms(phoneE164: string, text: string): Promise<void> {
    const mode = process.env.SMS_MODE ?? 'console';
    if (mode === 'console') {
      this.logger.log(`[SMS sandbox] to ${phoneE164}: ${text}`);
      return;
    }
    if (mode === 'smshub') return this.sendViaSmsHub(phoneE164, text);
    if (mode !== 'smsethiopia') {
      throw new Error(`SMS_MODE=${mode} has no gateway configured`);
    }
    return this.sendViaSmsEthiopia(phoneE164, text);
  }

  /**
   * SMSHub (https://smshub.et/docs): Bearer key, `{ msisdn, text }`, success is
   * `{ status: "success", data: { message_id, message_status: "queued" } }`.
   * SMSHub appends the account's signature to every message and rejects texts
   * that read as betting or gambling, so OTP wording must stay neutral.
   */
  private async sendViaSmsHub(phoneE164: string, text: string): Promise<void> {
    const apiKey = process.env.SMSHUB_API_KEY;
    if (!apiKey) {
      throw new Error('SMSHUB_API_KEY is required when SMS_MODE=smshub');
    }
    const response = await fetch(SMS_HUB_SEND_URL, {
      method: 'POST',
      headers: { Authorization: `Bearer ${apiKey}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ msisdn: phoneE164.replace(/^\+/, ''), text }),
      signal: AbortSignal.timeout(10_000),
    });
    const body = await response.text().catch(() => '');
    let payload: { status?: unknown; data?: { message_id?: unknown } } = {};
    try {
      payload = JSON.parse(body) as typeof payload;
    } catch {
      // Reported below with the raw text.
    }
    if (!response.ok || payload.status !== 'success') {
      const reason = gatewayReason(body);
      throw new Error(`SMSHub SMS request failed with HTTP ${response.status}${reason ? `: ${reason}` : ''}`);
    }
    this.logger.log(`SMSHub accepted SMS ${String(payload.data?.message_id ?? '')}`);
  }

  private async sendViaSmsEthiopia(phoneE164: string, text: string): Promise<void> {
    const apiKey = process.env.SMS_API_KEY;
    if (!apiKey) {
      throw new Error('SMS_API_KEY is required when SMS_MODE=smsethiopia');
    }

    const response = await fetch(SMS_ETHIOPIA_SEND_URL, {
      method: 'POST',
      headers: {
        KEY: apiKey,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ msisdn: phoneE164.replace(/^\+/, ''), text }),
      signal: AbortSignal.timeout(10_000),
    });

    if (!response.ok) {
      const reason = gatewayReason(await response.text().catch(() => ''));
      throw new Error(
        `SMSEthiopia SMS request failed with HTTP ${response.status}${reason ? `: ${reason}` : ''}`,
      );
    }

    const payload: unknown = await response.json();
    if (!isAcceptedSmsResponse(payload)) {
      throw new Error('SMSEthiopia did not accept the SMS request');
    }
  }

  async sendEmail(to: string, subject: string, text: string): Promise<void> {
    if ((process.env.EMAIL_MODE ?? 'console') === 'console') {
      this.logger.log(`[Email sandbox] to ${to}: ${subject}\n${text}`);
      return;
    }
    throw new Error(
      `EMAIL_MODE=${process.env.EMAIL_MODE} has no gateway configured`,
    );
  }
}
