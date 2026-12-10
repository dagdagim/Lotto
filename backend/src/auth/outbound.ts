import { Injectable, Logger } from '@nestjs/common';

const SMS_ETHIOPIA_SEND_URL = 'https://smsethiopia.com/api/sms/send';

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
      if (typeof message === 'string') return message.slice(0, 300);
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
 * the server log; `smsethiopia` mode sends SMS through the SMSEthiopia API.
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
    if (mode !== 'smsethiopia') {
      throw new Error(`SMS_MODE=${mode} has no gateway configured`);
    }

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
