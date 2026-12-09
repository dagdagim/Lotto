/**
 * Normalises Ethiopian mobile input (`0911223344`, `911223344`,
 * `+251 911 22 33 44`) to E.164 `+2519XXXXXXXX` / `+2517XXXXXXXX`.
 */
export function normalizeEthiopianPhone(input: string): string | null {
  const cleaned = input.replace(/[\s\-()]/g, '');
  if (!cleaned) return null;
  let local: string;
  if (cleaned.startsWith('+251')) local = cleaned.slice(4);
  else if (cleaned.startsWith('251')) local = cleaned.slice(3);
  else if (cleaned.startsWith('0')) local = cleaned.slice(1);
  else local = cleaned;
  return /^[79]\d{8}$/.test(local) ? `+251${local}` : null;
}
