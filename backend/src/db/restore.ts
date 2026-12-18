/**
 * Lists the nightly backups, downloads one, or restores one into a database.
 *
 *   npm run db:backups                         list backups in Vercel Blob
 *   npm run db:backups -- --download <path>    save one to ./backups/ (still encrypted)
 *   DATABASE_URL=<target> npm run db:restore -- <file or blob path> --yes
 *
 * Needs BLOB_READ_WRITE_TOKEN to list or download and BACKUP_KEY to restore.
 * Restoring REPLACES every row in the target database: migrate it to the
 * backup's schema first, and never point it at production by accident.
 */
import '../env.js';
import { list } from '@vercel/blob';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import pg from 'pg';
import {
  backupKey,
  importDatabase,
  openDump,
} from '../backup/backup-format.js';
import { BACKUP_PREFIX } from '../backup/backup.service.js';

const args = process.argv.slice(2);
const command = args[0] === 'restore' ? 'restore' : 'list';
const rest = args.slice(1);

async function blobs() {
  const all = [];
  let cursor: string | undefined;
  do {
    const page = await list({ prefix: BACKUP_PREFIX, cursor, limit: 1000 });
    all.push(...page.blobs);
    cursor = page.hasMore ? page.cursor : undefined;
  } while (cursor);
  return all.sort((a, b) => b.uploadedAt.getTime() - a.uploadedAt.getTime());
}

async function load(source: string): Promise<Buffer> {
  if (!source.startsWith(BACKUP_PREFIX) && !source.startsWith('https://'))
    return readFileSync(source);
  const blob = (await blobs()).find(
    (b) => b.pathname === source || b.url === source,
  );
  if (!blob) throw new Error(`No backup ${source}`);
  const response = await fetch(blob.url);
  if (!response.ok) throw new Error(`Download failed: ${response.status}`);
  return Buffer.from(await response.arrayBuffer());
}

if (command === 'list') {
  const download = rest.indexOf('--download');
  if (download >= 0) {
    const source = rest[download + 1];
    const data = await load(source);
    mkdirSync('backups', { recursive: true });
    const file = join('backups', basename(source));
    writeFileSync(file, data);
    console.log(`Saved ${file} (${data.length} bytes, encrypted)`);
  } else {
    for (const b of await blobs()) {
      console.log(
        `${b.uploadedAt.toISOString()}  ${(b.size / 1024).toFixed(0).padStart(7)} KB  ${b.pathname}`,
      );
    }
  }
} else {
  const source = rest.find((a) => !a.startsWith('--'));
  if (!source) throw new Error('Give a backup file or blob path');
  if (!rest.includes('--yes')) {
    throw new Error(
      'Restoring replaces every row in DATABASE_URL. Add --yes to confirm.',
    );
  }
  const dump = openDump(await load(source), backupKey());
  const client = new pg.Client({ connectionString: process.env.DATABASE_URL });
  await client.connect();
  try {
    const { rows } = await importDatabase(client, dump);
    console.log(
      `Restored ${rows} rows from the backup of ${dump.createdAt} into ${new URL(process.env.DATABASE_URL!).host}.`,
    );
  } finally {
    await client.end();
  }
}
