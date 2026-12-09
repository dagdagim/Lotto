import type { AdminRow, UserRow } from '../db/schema.js';

export type SafeUser = Omit<UserRow, 'passwordHash'>;
export type SafeAdmin = Omit<AdminRow, 'passwordHash'>;

/** Who is calling: an app customer or an admin-web operator. */
export type Principal =
  | { kind: 'user'; id: string; user: SafeUser }
  | { kind: 'admin'; id: string; admin: SafeAdmin };

declare module '@nestjs/authentication' {
  interface AuthenticationTypes {
    user: Principal;
    refreshTokens: false;
  }
}
