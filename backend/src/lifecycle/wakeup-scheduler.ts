import { Injectable, Logger } from '@nestjs/common';
import type { AuctionRow } from '../db/schema.js';
import { tickUrl } from './qstash.js';
import { REMINDER_STAGES } from './reminders.js';

/** QStash's free plan delays messages by at most 7 days; the daily cron books the rest later. */
const MAX_DELAY_MS = 7 * 24 * 3600_000 - 3600_000;

type Lot = Pick<AuctionRow, 'id' | 'status' | 'opensAt' | 'closesAt'>;

/**
 * Books QStash wake-ups that run the lifecycle pass at the moments a lot
 * changes: when it opens, at each closing reminder, and just after it closes
 * (settlement and the winner notice). Serverless hosts have no timer of their
 * own, so without these, reminders would wait for the next incoming request.
 *
 * Every wake-up runs the whole (idempotent) pass, so a stale one left over
 * after a lot is edited does nothing harmful. A no-op without QSTASH_TOKEN
 * and API_PUBLIC_URL (local development keeps the 10 s in-process timer).
 */
@Injectable()
export class WakeupScheduler {
  private readonly logger = new Logger(WakeupScheduler.name);

  get enabled(): boolean {
    return Boolean(process.env.QSTASH_TOKEN && tickUrl());
  }

  /** Wake-up times for a lot, in ms since epoch, within QStash's delay limit. */
  static wakeupsFor(lot: Lot, now = Date.now()): number[] {
    if (lot.status !== 'upcoming' && lot.status !== 'live') return [];
    const closes = lot.closesAt.getTime();
    const times = [
      lot.opensAt.getTime(),
      ...REMINDER_STAGES.map(({ beforeCloseMs }) => closes - beforeCloseMs),
      closes + 1_000,
    ];
    return [...new Set(times)].filter((t) => t > now && t <= now + MAX_DELAY_MS).sort((a, b) => a - b);
  }

  /** Never throws: a failed booking must not fail the admin action that triggered it. */
  async scheduleFor(lot: Lot): Promise<void> {
    if (!this.enabled) return;
    await Promise.all(WakeupScheduler.wakeupsFor(lot).map((at) => this.publish(lot.id, at)));
  }

  private async publish(lotId: string, at: number): Promise<void> {
    const base = (process.env.QSTASH_URL ?? 'https://qstash.upstash.io').replace(/\/+$/, '');
    try {
      const response = await fetch(`${base}/v2/publish/${tickUrl()}`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${process.env.QSTASH_TOKEN}`,
          'Content-Type': 'application/json',
          // Seconds; rounded up so a reminder never fires before its moment.
          'Upstash-Not-Before': String(Math.ceil(at / 1000)),
          'Upstash-Deduplication-Id': `${lotId}-${at}`,
          'Upstash-Retries': '2',
        },
        body: JSON.stringify({ lotId, at }),
        signal: AbortSignal.timeout(8_000),
      });
      if (!response.ok) this.logger.warn(`QStash booking failed for ${lotId}: HTTP ${response.status}`);
    } catch (error) {
      this.logger.warn(`QStash booking failed for ${lotId}: ${(error as Error).message}`);
    }
  }
}
