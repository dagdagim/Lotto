import { HttpException, HttpStatus } from '@nestjs/common';

/**
 * Error body shared by every endpoint:
 * `{ statusCode, code, message, recoveryHint? }`. `code` is stable and
 * machine-readable; clients map it to their own failure types.
 */
export function appError(
  status: HttpStatus,
  code: string,
  message: string,
  extra: { recoveryHint?: string; [key: string]: unknown } = {},
): HttpException {
  return new HttpException({ statusCode: status, code, message, ...extra }, status);
}

/** PostgreSQL unique violation (23505), unwrapping Drizzle's error chain. */
export function isUniqueViolation(error: unknown): boolean {
  for (
    let e = error as { code?: string; cause?: unknown } | undefined;
    e;
    e = e.cause as typeof e
  ) {
    if (e.code === '23505') return true;
  }
  return false;
}
