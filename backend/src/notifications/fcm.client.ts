import { Injectable, Logger } from '@nestjs/common';
import { createSign } from 'node:crypto';

/** Google service-account key, as downloaded from Firebase (Project settings → Service accounts). */
type ServiceAccount = { project_id: string; client_email: string; private_key: string; token_uri?: string };

export type PushMessage = {
  token: string;
  title: string;
  body: string;
  /** String-only key/values delivered to the app (deep-link target etc.). */
  data: Record<string, string>;
};

/** Result for one device: `invalid` means the token is dead and should be forgotten. */
export type PushResult = 'sent' | 'invalid' | 'failed';

/** Android channel the app creates with high importance, so messages pop up as heads-up alerts. */
export const ANDROID_CHANNEL_ID = 'nati_alerts';

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

function readServiceAccount(): ServiceAccount | null {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT?.trim();
  if (!raw) return null;
  // Accept the JSON itself or base64 of it (easier to paste into some dashboards).
  const json = raw.startsWith('{') ? raw : Buffer.from(raw, 'base64').toString('utf8');
  const parsed = JSON.parse(json) as ServiceAccount;
  if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
    throw new Error('FIREBASE_SERVICE_ACCOUNT is missing project_id, client_email or private_key');
  }
  return parsed;
}

const base64url = (input: string | Buffer) => Buffer.from(input).toString('base64url');

/**
 * Firebase Cloud Messaging over the HTTP v1 API, authenticated with a service
 * account (OAuth2 JWT bearer grant). No-op when FIREBASE_SERVICE_ACCOUNT is unset.
 */
@Injectable()
export class FcmClient {
  private readonly logger = new Logger(FcmClient.name);
  private readonly account = readServiceAccount();
  private accessToken: { value: string; expiresAt: number } | null = null;

  get enabled(): boolean {
    return this.account !== null;
  }

  async send(message: PushMessage): Promise<PushResult> {
    if (!this.account) return 'failed';
    const response = await fetch(`https://fcm.googleapis.com/v1/projects/${this.account.project_id}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${await this.token()}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        message: {
          token: message.token,
          notification: { title: message.title, body: message.body },
          data: message.data,
          android: {
            priority: 'HIGH',
            notification: { channel_id: ANDROID_CHANNEL_ID, color: '#C8462A', sound: 'default' },
          },
          apns: { payload: { aps: { sound: 'default' } } },
        },
      }),
      signal: AbortSignal.timeout(8_000),
    });
    if (response.ok) return 'sent';

    const detail = await response.text();
    // 404 UNREGISTERED: app uninstalled or token rotated. 400 INVALID_ARGUMENT on the token: never valid.
    if (response.status === 404 || (response.status === 400 && /registration token|INVALID_ARGUMENT/.test(detail))) {
      return 'invalid';
    }
    this.logger.warn(`FCM send failed with HTTP ${response.status}: ${detail.slice(0, 300)}`);
    return 'failed';
  }

  /** OAuth2 access token for FCM, cached until a minute before it expires. */
  private async token(): Promise<string> {
    const account = this.account!;
    if (this.accessToken && this.accessToken.expiresAt > Date.now() + 60_000) return this.accessToken.value;

    const tokenUri = account.token_uri ?? 'https://oauth2.googleapis.com/token';
    const now = Math.floor(Date.now() / 1000);
    const header = base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
    const claims = base64url(
      JSON.stringify({ iss: account.client_email, scope: SCOPE, aud: tokenUri, iat: now, exp: now + 3600 }),
    );
    const signature = createSign('RSA-SHA256').update(`${header}.${claims}`).sign(account.private_key);
    const assertion = `${header}.${claims}.${base64url(signature)}`;

    const response = await fetch(tokenUri, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
      signal: AbortSignal.timeout(8_000),
    });
    if (!response.ok) {
      throw new Error(`Google OAuth token request failed with HTTP ${response.status}`);
    }
    const body = (await response.json()) as { access_token: string; expires_in: number };
    this.accessToken = { value: body.access_token, expiresAt: Date.now() + body.expires_in * 1000 };
    return body.access_token;
  }
}
