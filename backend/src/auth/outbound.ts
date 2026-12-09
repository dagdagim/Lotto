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
      throw new Error(
        `SMSEthiopia SMS request failed with HTTP ${response.status}`,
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
