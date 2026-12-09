const STRICT_BID = /^\d{1,2}\.\d{2}$/;

/**
 * Parses a bid amount sent as an exact two-decimal string ("0.01".."99.99")
 * and returns its canonical NUMERIC(4,2) text, or null when invalid.
 * Never goes through floating point.
 */
export function parseBidAmount(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!STRICT_BID.test(trimmed)) return null;
  const [whole, frac] = trimmed.split('.');
  const minor = Number(whole) * 100 + Number(frac);
  if (minor < 1 || minor > 9999) return null;
  return formatMinor(minor);
}

/** 135 -> "1.35" */
export function formatMinor(minor: number): string {
  return `${Math.trunc(minor / 100)}.${String(minor % 100).padStart(2, '0')}`;
}

/** Normalises a NUMERIC string from PostgreSQL ("1.30") to the API form. */
export function canonicalAmount(numeric: string): string {
  const [whole, frac = '00'] = numeric.split('.');
  return `${Number(whole)}.${frac.padEnd(2, '0').slice(0, 2)}`;
}

/** Ticket price used when the admin doesn't set one. Each lot stores its own. */
export const DEFAULT_TICKET_PRICE_ETB = 50;
export const MAX_TICKET_PRICE_ETB = 10_000;

/** "50 ETB" from santim; prices are whole birr. */
export function ticketPriceLabel(minor: number): string {
  return `${(minor / 100).toLocaleString('en-US')} ETB`;
}
