import type { Database } from '../db/database.js';
import type { FcmClient, PushMessage, PushResult } from './fcm.client.js';
import { PushDispatcher } from './push-dispatcher.js';

const row = (id: string, userId: string, auctionId: string | null = null) => ({
  id,
  user_id: userId,
  type: 'results_available',
  title: `Title ${id}`,
  body: `Body ${id}`,
  auction_id: auctionId,
});

/** Just enough of the Drizzle surface PushDispatcher uses. */
function fakeDb(claimed: ReturnType<typeof row>[], tokens: { token: string; userId: string }[]) {
  const deleted: unknown[] = [];
  const db = {
    execute: vi.fn().mockResolvedValueOnce({ rows: claimed }).mockResolvedValue({ rows: [] }),
    select: () => ({ from: () => ({ where: async () => tokens }) }),
    delete: () => ({ where: async (condition: unknown) => void deleted.push(condition) }),
  };
  return { db: db as unknown as Database, execute: db.execute, deleted };
}

function fakeFcm(results: Record<string, PushResult> = {}, enabled = true) {
  const sent: PushMessage[] = [];
  const fcm = {
    enabled,
    send: vi.fn(async (m: PushMessage) => {
      sent.push(m);
      return results[m.token] ?? 'sent';
    }),
  };
  return { fcm: fcm as unknown as FcmClient, sent };
}

describe('PushDispatcher', () => {
  it('does nothing until notifications were written', async () => {
    const { db, execute } = fakeDb([row('n1', 'u1')], []);
    await new PushDispatcher(db, fakeFcm().fcm).dispatchPending();
    expect(execute).not.toHaveBeenCalled();
  });

  it('does nothing when FCM is not configured', async () => {
    const { db, execute } = fakeDb([row('n1', 'u1')], []);
    const dispatcher = new PushDispatcher(db, fakeFcm({}, false).fcm);
    dispatcher.markPending();
    await dispatcher.dispatchPending();
    expect(execute).not.toHaveBeenCalled();
  });

  it("sends each claimed notification to every one of its user's devices, with deep-link data", async () => {
    const { db } = fakeDb(
      [row('n1', 'u1', 'auc_9'), row('n2', 'u2')],
      [
        { token: 'phone-a', userId: 'u1' },
        { token: 'tablet-a', userId: 'u1' },
        { token: 'phone-b', userId: 'u2' },
      ],
    );
    const { fcm, sent } = fakeFcm();
    const dispatcher = new PushDispatcher(db, fcm);
    dispatcher.markPending();
    await dispatcher.dispatchPending();

    expect(sent.map((m) => m.token).sort()).toEqual(['phone-a', 'phone-b', 'tablet-a']);
    expect(sent.find((m) => m.token === 'phone-a')).toMatchObject({
      title: 'Title n1',
      data: { notificationId: 'n1', type: 'results_available', auctionId: 'auc_9' },
    });
    expect(sent.find((m) => m.token === 'phone-b')!.data).not.toHaveProperty('auctionId');
  });

  it('forgets tokens FCM reports as invalid, and only those', async () => {
    const { db, deleted } = fakeDb([row('n1', 'u1')], [
      { token: 'alive', userId: 'u1' },
      { token: 'uninstalled', userId: 'u1' },
    ]);
    const dispatcher = new PushDispatcher(db, fakeFcm({ uninstalled: 'invalid' }).fcm);
    dispatcher.markPending();
    await dispatcher.dispatchPending();
    expect(deleted).toHaveLength(1);

    const { db: db2, deleted: deleted2 } = fakeDb([row('n1', 'u1')], [{ token: 'alive', userId: 'u1' }]);
    const d2 = new PushDispatcher(db2, fakeFcm({ alive: 'failed' }).fcm);
    d2.markPending();
    await d2.dispatchPending();
    expect(deleted2).toHaveLength(0);
  });

  it('never throws when the database fails, and retries on the next dispatch', async () => {
    const { db, execute } = fakeDb([], []);
    execute.mockReset().mockRejectedValueOnce(new Error('connection reset')).mockResolvedValue({ rows: [] });
    const dispatcher = new PushDispatcher(db, fakeFcm().fcm);
    dispatcher.markPending();
    await expect(dispatcher.dispatchPending()).resolves.toBeUndefined();
    await dispatcher.dispatchPending();
    expect(execute).toHaveBeenCalledTimes(2);
  });
});
