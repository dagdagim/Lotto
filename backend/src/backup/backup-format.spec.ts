import { randomBytes } from 'node:crypto';
import { describe, expect, it } from 'vitest';
import { backupKey, openDump, sealDump, type DatabaseDump } from './backup-format.js';

const dump: DatabaseDump = {
  version: 1,
  createdAt: '2026-12-18T23:00:00.000Z',
  schemaVersion: '1797000000000',
  sequences: { ticket_ref_seq: '120' },
  tables: [{ name: 'faqs', rows: [{ id: 'faq_1', question: 'Ç?', answer: 'ሰላም' }] }],
};

describe('backup sealing', () => {
  const key = randomBytes(32);

  it('round-trips a dump', () => {
    expect(openDump(sealDump(dump, key), key)).toEqual(dump);
  });

  it('never stores the data in the clear', () => {
    expect(sealDump(dump, key).includes(Buffer.from('faq_1'))).toBe(false);
  });

  it('refuses the wrong key and a tampered file', () => {
    const sealed = sealDump(dump, key);
    expect(() => openDump(sealed, randomBytes(32))).toThrow();
    const tampered = Buffer.from(sealed);
    tampered[tampered.length - 1] ^= 1;
    expect(() => openDump(tampered, key)).toThrow();
    expect(() => openDump(Buffer.from('plain text'), key)).toThrow('Not a Nati Lotto backup file');
  });

  it('wants a 32-byte key', () => {
    expect(() => backupKey('short')).toThrow('BACKUP_KEY');
    expect(backupKey(key.toString('base64'))).toEqual(key);
  });
});
