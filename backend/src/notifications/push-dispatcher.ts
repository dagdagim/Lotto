import { Injectable, Logger } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { inArray, sql } from 'drizzle-orm';
import type { Database } from '../db/database.js';
import { deviceTokens } from '../db/schema.js';
import { FcmClient, type PushResult } from './fcm.client.js';

type ClaimedRow = { id: string; user_id: string; type: string; title: string; body: string; auction_id: string | null };

const BATCH = 500;
const MAX_BATCHES = 6;
const CONCURRENCY = 10;
/** Older pending rows are skipped: a push about an hour-old event is noise. */
const MAX_AGE = sql`interval '1 hour'`;

/**
 * Sends pending notifications as phone pushes (transactional outbox).
 *
 * `NotificationsService.notify()` only inserts rows, often inside a caller's
 * transaction. Once that work has committed, `dispatchPending()` claims rows
 * with `pushed_at is null` (FOR UPDATE SKIP LOCKED, so concurrent instances
 * never send one twice) and pushes them to the user's registered devices.
 * It runs after each request that wrote notifications (PushDispatchInterceptor)
 * and after each lifecycle pass.
 */
@Injectable()
export class PushDispatcher {
  private readonly logger = new Logger(PushDispatcher.name);
  /** This instance wrote notifications since its last dispatch. */
  private pending = false;
  private running: Promise<void> | null = null;

  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly fcm: FcmClient,
  ) {}

  markPending(): void {
    this.pending = true;
  }

  /** Never throws: push delivery must not fail the request that triggered it. */
  async dispatchPending(): Promise<void> {
    if (!this.pending || !this.fcm.enabled) return;
    this.pending = false;
    this.running ??= this.run().finally(() => (this.running = null));
    await this.running;
  }

  private async run(): Promise<void> {
    try {
      for (let i = 0; i < MAX_BATCHES; i++) {
        const claimed = await this.claim();
        if (claimed.length === 0) return;
        await this.deliver(claimed);
        if (claimed.length < BATCH) return;
      }
      this.pending = true; // more left: the next request continues
    } catch (error) {
      this.pending = true;
      this.logger.error('Push dispatch failed', error as Error);
    }
  }

  private async claim(): Promise<ClaimedRow[]> {
    const result = await this.db.execute<ClaimedRow>(sql`
      update notifications set pushed_at = now()
      where id in (
        select id from notifications
        where pushed_at is null and created_at > now() - ${MAX_AGE}
        order by created_at
        limit ${BATCH}
        for update skip locked
      )
      returning id, user_id, type, title, body, auction_id`);
    return result.rows;
  }

  private async deliver(rows: ClaimedRow[]): Promise<void> {
    const userIds = [...new Set(rows.map((r) => r.user_id))];
    const tokens = await this.db
      .select({ token: deviceTokens.token, userId: deviceTokens.userId })
      .from(deviceTokens)
      .where(inArray(deviceTokens.userId, userIds));
    const byUser = new Map<string, string[]>();
    for (const t of tokens) byUser.set(t.userId, [...(byUser.get(t.userId) ?? []), t.token]);

    const jobs = rows.flatMap((row) =>
      (byUser.get(row.user_id) ?? []).map((token) => ({
        token,
        title: row.title,
        body: row.body,
        data: {
          notificationId: row.id,
          type: row.type,
          ...(row.auction_id ? { auctionId: row.auction_id } : {}),
        },
      })),
    );
    if (jobs.length === 0) return;

    const dead = new Set<string>();
    let sent = 0;
    for (let i = 0; i < jobs.length; i += CONCURRENCY) {
      const results = await Promise.all(
        jobs.slice(i, i + CONCURRENCY).map((job) =>
          this.fcm.send(job).catch((error: unknown): PushResult => {
            this.logger.warn(`FCM send error: ${(error as Error).message}`);
            return 'failed';
          }),
        ),
      );
      results.forEach((result, j) => {
        if (result === 'sent') sent++;
        if (result === 'invalid') dead.add(jobs[i + j].token);
      });
    }
    if (dead.size) await this.db.delete(deviceTokens).where(inArray(deviceTokens.token, [...dead]));
    this.logger.log(`Pushed ${sent}/${jobs.length} message(s) for ${rows.length} notification(s); removed ${dead.size} dead token(s)`);
  }
}
