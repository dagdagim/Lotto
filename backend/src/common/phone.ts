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

/**
 * A winner's number as other players see it: local format with the middle
 * digits hidden (`+251911223344` → `091****344`), so it can be recognised but
 * not dialled.
 */
export function maskPhone(e164: string): string {
  const digits = e164.replace(/\D/g, '');
  const local =
    digits.startsWith('251') && digits.length === 12
      ? `0${digits.slice(3)}`
      : digits;
  if (local.length < 7) return '****';
  return `${local.slice(0, 3)}${'*'.repeat(local.length - 6)}${local.slice(-3)}`;
}
