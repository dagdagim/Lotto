import { Injectable, Logger } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { del, list, put } from '@vercel/blob';
import {
  escapeHtml,
  sendAdminMessage,
  adminWebUrl,
} from '../common/telegram.js';
import type { Pool } from 'pg';
import type { Database } from '../db/database.js';
import { backupKey, exportDatabase, sealDump } from './backup-format.js';

export const BACKUP_PREFIX = 'backups/';
/** Backups older than this are deleted, but the newest MIN_KEPT always stay. */
const KEEP_DAYS = 30;
const MIN_KEPT = 7;

export type BackupResult = {
  pathname: string;
  bytes: number;
  tables: number;
  rows: number;
  deleted: number;
};

/**
 * The nightly backup: the whole database, encrypted with BACKUP_KEY, stored in
 * Vercel Blob under backups/ with a random suffix. The store is public, so the
 * encryption is what protects the data: without the key a file is unreadable.
 */
@Injectable()
export class BackupService {
  private readonly logger = new Logger(BackupService.name);

  constructor(@InjectDrizzle() private readonly db: Database) {}

  async run(now = new Date()): Promise<BackupResult> {
    try {
      const key = backupKey();
      // drizzle(url) keeps its pg Pool on $client; the injected type omits it.
      const pool = (this.db as Database & { $client: Pool }).$client;
      const client = await pool.connect();
      let dump;
      try {
        dump = await exportDatabase(client);
      } finally {
        client.release();
      }
      const sealed = sealDump(dump, key);
      const stamp = now.toISOString().slice(0, 16).replace(/[:T]/g, '-');
      const blob = await put(
        `${BACKUP_PREFIX}nati-lotto-${stamp}.nlb`,
        sealed,
        {
          access: 'public',
          addRandomSuffix: true,
          contentType: 'application/octet-stream',
        },
      );
      const deleted = await this.prune(now);
      const result = {
        pathname: blob.pathname,
        bytes: sealed.length,
        tables: dump.tables.length,
        rows: dump.tables.reduce((n, t) => n + t.rows.length, 0),
        deleted,
      };
      this.logger.log('Backup stored', result);
      return result;
    } catch (error) {
      const reason = error instanceof Error ? error.message : String(error);
      this.logger.error('Backup failed', { reason });
      await sendAdminMessage(
        `<b>⚠️ Nightly database backup failed</b>\n${escapeHtml(reason.slice(0, 300))}`,
        { text: 'Open admin', url: adminWebUrl('/') },
        { job: 'backup' },
      );
      throw error;
    }
  }

  /** Deletes backups past KEEP_DAYS, always keeping the newest MIN_KEPT. */
  private async prune(now: Date): Promise<number> {
    const blobs = [];
    let cursor: string | undefined;
    do {
      const page = await list({ prefix: BACKUP_PREFIX, cursor, limit: 1000 });
      blobs.push(...page.blobs);
      cursor = page.hasMore ? page.cursor : undefined;
    } while (cursor);
    blobs.sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime());
    const cutoff = now.getTime() - KEEP_DAYS * 24 * 60 * 60 * 1000;
    const old = blobs
      .slice(MIN_KEPT)
      .filter((b) => b.uploadedAt.getTime() < cutoff);
    if (old.length) await del(old.map((b) => b.url));
    return old.length;
  }
}
