import { createVerify, generateKeyPairSync } from 'node:crypto';
import { FcmClient } from './fcm.client.js';

const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const account = {
  project_id: 'nati-test',
  client_email: 'push@nati-test.iam.gserviceaccount.com',
  private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }).toString(),
};
const message = { token: 'device-token-123', title: 'Results ready', body: 'LOT-1 closed', data: { auctionId: 'auc_1' } };

function json(status: number, body: unknown) {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

describe('FcmClient', () => {
  const fetchMock = vi.fn<typeof fetch>();

  beforeEach(() => {
    fetchMock.mockReset();
    vi.stubGlobal('fetch', fetchMock);
    process.env.FIREBASE_SERVICE_ACCOUNT = JSON.stringify(account);
  });

  afterEach(() => {
    vi.unstubAllGlobals();
    delete process.env.FIREBASE_SERVICE_ACCOUNT;
  });

  it('is disabled and sends nothing without a service account', async () => {
    delete process.env.FIREBASE_SERVICE_ACCOUNT;
    const client = new FcmClient();
    expect(client.enabled).toBe(false);
    expect(await client.send(message)).toBe('failed');
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('accepts the service account as base64', () => {
    process.env.FIREBASE_SERVICE_ACCOUNT = Buffer.from(JSON.stringify(account)).toString('base64');
    expect(new FcmClient().enabled).toBe(true);
  });

  it('signs a JWT, sends a high-priority message on the alerts channel, and reuses the token', async () => {
    fetchMock.mockImplementation(async (url) =>
      String(url).includes('oauth2') ? json(200, { access_token: 'ya29.test', expires_in: 3600 }) : json(200, { name: 'm/1' }),
    );
    const client = new FcmClient();

    expect(await client.send(message)).toBe('sent');
    expect(await client.send(message)).toBe('sent');

    const oauthCalls = fetchMock.mock.calls.filter(([url]) => String(url).includes('oauth2'));
    expect(oauthCalls).toHaveLength(1);
    const assertion = new URLSearchParams(String(oauthCalls[0][1]!.body)).get('assertion')!;
    const [header, claims, signature] = assertion.split('.');
    const verified = createVerify('RSA-SHA256').update(`${header}.${claims}`).verify(publicKey, Buffer.from(signature, 'base64url'));
    expect(verified).toBe(true);
    expect(JSON.parse(Buffer.from(claims, 'base64url').toString())).toMatchObject({
      iss: account.client_email,
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
    });

    const [sendUrl, sendInit] = fetchMock.mock.calls.find(([url]) => String(url).includes('fcm.googleapis.com'))!;
    expect(sendUrl).toBe('https://fcm.googleapis.com/v1/projects/nati-test/messages:send');
    expect((sendInit!.headers as Record<string, string>).Authorization).toBe('Bearer ya29.test');
    expect(JSON.parse(String(sendInit!.body)).message).toMatchObject({
      token: 'device-token-123',
      notification: { title: 'Results ready', body: 'LOT-1 closed' },
      data: { auctionId: 'auc_1' },
      android: { priority: 'HIGH', notification: { channel_id: 'nati_alerts' } },
    });
  });

  it('reports unregistered tokens as invalid and other errors as failed', async () => {
    const client = new FcmClient();
    fetchMock.mockResolvedValueOnce(json(200, { access_token: 't', expires_in: 3600 }));
    fetchMock.mockResolvedValueOnce(json(404, { error: { status: 'NOT_FOUND', details: [{ errorCode: 'UNREGISTERED' }] } }));
    expect(await client.send(message)).toBe('invalid');

    fetchMock.mockResolvedValueOnce(json(400, { error: { status: 'INVALID_ARGUMENT', message: 'The registration token is not a valid FCM registration token' } }));
    expect(await client.send(message)).toBe('invalid');

    fetchMock.mockResolvedValueOnce(json(503, { error: { status: 'UNAVAILABLE' } }));
    expect(await client.send(message)).toBe('failed');
  });
});
