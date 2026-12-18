/**
 * Logical database backups: every public table as JSON, plus sequence values
 * and the last applied migration, gzipped and sealed with AES-256-GCM.
 *
 * A backup restores into a database migrated to the same schema (run
 * `npm run db:migrate` first): see src/db/restore.ts.
 */
import { createCipheriv, createDecipheriv, randomBytes } from 'node:crypto';
import { gunzipSync, gzipSync } from 'node:zlib';
import type { ClientBase } from 'pg';

const MAGIC = Buffer.from('NLB1');
const IV_BYTES = 12;
const TAG_BYTES = 16;

export type DatabaseDump = {
  version: 1;
  createdAt: string;
  /** created_at of the newest applied migration; a restore needs the same. */
  schemaVersion: string | null;
  sequences: Record<string, string>;
  /** Rows per table, in an order that satisfies foreign keys. */
  tables: { name: string; rows: unknown[] }[];
};

const ident = (name: string) => `"${name.replace(/"/g, '""')}"`;

/** Public tables ordered so every table comes after the tables it references. */
export async function tablesInDependencyOrder(
  db: ClientBase,
): Promise<string[]> {
  const tables = (
    await db.query<{ name: string }>(
      `select tablename as name from pg_tables where schemaname = 'public' order by 1`,
    )
  ).rows.map((r) => r.name);
  const edges = (
    await db.query<{ child: string; parent: string }>(`
      select c.relname as child, p.relname as parent
      from pg_constraint k
      join pg_class c on c.oid = k.conrelid
      join pg_class p on p.oid = k.confrelid
      where k.contype = 'f' and k.connamespace = 'public'::regnamespace and k.conrelid <> k.confrelid`)
  ).rows;
  const parents = new Map(tables.map((t) => [t, new Set<string>()]));
  for (const { child, parent } of edges) parents.get(child)?.add(parent);

  const ordered: string[] = [];
  const placed = new Set<string>();
  while (ordered.length < tables.length) {
    const ready = tables.filter(
      (t) => !placed.has(t) && [...parents.get(t)!].every((p) => placed.has(p)),
    );
    if (ready.length === 0)
      throw new Error(
        'Foreign keys form a cycle; cannot order tables for backup',
      );
    for (const t of ready) {
      ordered.push(t);
      placed.add(t);
    }
  }
  return ordered;
}

async function schemaVersion(db: ClientBase): Promise<string | null> {
  const exists = await db.query(
    `select to_regclass('drizzle.__drizzle_migrations') as t`,
  );
  if (!exists.rows[0].t) return null;
  const row = await db.query<{ v: string | null }>(
    `select max(created_at)::text as v from drizzle.__drizzle_migrations`,
  );
  return row.rows[0].v;
}

/** Reads the whole database in one repeatable-read snapshot. */
export async function exportDatabase(db: ClientBase): Promise<DatabaseDump> {
  await db.query('begin isolation level repeatable read read only');
  try {
    const order = await tablesInDependencyOrder(db);
    const tables: DatabaseDump['tables'] = [];
    for (const name of order) {
      const { rows } = await db.query<{ rows: unknown[] }>(
        `select coalesce(json_agg(t), '[]'::json) as rows from ${ident(name)} t`,
      );
      tables.push({ name, rows: rows[0].rows });
    }
    const sequences: Record<string, string> = {};
    const seqs = await db.query<{ name: string; value: string | null }>(
      `select sequencename as name, last_value::text as value from pg_sequences where schemaname = 'public'`,
    );
    for (const s of seqs.rows)
      if (s.value !== null) sequences[s.name] = s.value;
    const dump: DatabaseDump = {
      version: 1,
      createdAt: new Date().toISOString(),
      schemaVersion: await schemaVersion(db),
      sequences,
      tables,
    };
    await db.query('commit');
    return dump;
  } catch (error) {
    await db.query('rollback').catch(() => undefined);
    throw error;
  }
}

/**
 * Replaces every public table's rows with the dump's, in one transaction.
 * The target must be on the same schema version.
 */
export async function importDatabase(
  db: ClientBase,
  dump: DatabaseDump,
): Promise<{ rows: number }> {
  if (dump.version !== 1)
    throw new Error(`Unknown backup version ${String(dump.version)}`);
  const target = await schemaVersion(db);
  if (target !== dump.schemaVersion) {
    throw new Error(
      `Schema mismatch: backup is at migration ${dump.schemaVersion}, database at ${target}. Check out the matching code and run db:migrate first.`,
    );
  }
  const order = await tablesInDependencyOrder(db);
  const byName = new Map(dump.tables.map((t) => [t.name, t.rows]));
  let rows = 0;
  await db.query('begin');
  try {
    await db.query(
      `truncate ${order.map(ident).join(', ')} restart identity cascade`,
    );
    for (const name of order) {
      const tableRows = byName.get(name) ?? [];
      if (tableRows.length === 0) continue;
      await db.query(
        `insert into ${ident(name)} select * from json_populate_recordset(null::${ident(name)}, $1::json)`,
        [JSON.stringify(tableRows)],
      );
      rows += tableRows.length;
    }
    for (const [name, value] of Object.entries(dump.sequences)) {
      await db.query(`select setval($1::regclass, $2::bigint)`, [
        `public.${ident(name)}`,
        value,
      ]);
    }
    await db.query('commit');
  } catch (error) {
    await db.query('rollback').catch(() => undefined);
    throw error;
  }
  return { rows };
}

/** The 32-byte key from BACKUP_KEY (base64). */
export function backupKey(raw = process.env.BACKUP_KEY): Buffer {
  const key = Buffer.from(raw ?? '', 'base64');
  if (key.length !== 32)
    throw new Error('BACKUP_KEY must be 32 random bytes, base64-encoded');
  return key;
}

/** gzip, then AES-256-GCM: MAGIC | iv | tag | ciphertext. */
export function sealDump(dump: DatabaseDump, key: Buffer): Buffer {
  const iv = randomBytes(IV_BYTES);
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  const body = Buffer.concat([
    cipher.update(gzipSync(JSON.stringify(dump))),
    cipher.final(),
  ]);
  return Buffer.concat([MAGIC, iv, cipher.getAuthTag(), body]);
}

export function openDump(sealed: Buffer, key: Buffer): DatabaseDump {
  if (!sealed.subarray(0, MAGIC.length).equals(MAGIC))
    throw new Error('Not a Nati Lotto backup file');
  const iv = sealed.subarray(MAGIC.length, MAGIC.length + IV_BYTES);
  const tag = sealed.subarray(
    MAGIC.length + IV_BYTES,
    MAGIC.length + IV_BYTES + TAG_BYTES,
  );
  const decipher = createDecipheriv('aes-256-gcm', key, iv);
  decipher.setAuthTag(tag);
  const zipped = Buffer.concat([
    decipher.update(sealed.subarray(MAGIC.length + IV_BYTES + TAG_BYTES)),
    decipher.final(),
  ]);
  return JSON.parse(gunzipSync(zipped).toString('utf8')) as DatabaseDump;
}
