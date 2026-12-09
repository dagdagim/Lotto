import { Injectable } from '@nestjs/common';
import {
  AuthenticationRegistry,
  JwtBearerProvider,
  type JwtClaims,
} from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { eq } from 'drizzle-orm';
import type { Database } from '../db/database.js';
import { admins, users } from '../db/schema.js';
import type { Principal } from './principal.js';

/**
 * Verifies `Authorization: Bearer <jwt>` and loads the caller on every
 * request, so suspensions, deletions and role changes apply immediately.
 * `sub` is a user id (`usr_...`) or an admin id (`adm_...`).
 */
@Injectable()
export class JwtAuth extends JwtBearerProvider<Principal> {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    registry: AuthenticationRegistry,
  ) {
    super();
    registry.registerProvider(this);
  }

  protected async validate({ sub }: JwtClaims): Promise<Principal | null> {
    if (!sub) return null;
    if (sub.startsWith('adm_')) {
      const [row] = await this.db.select().from(admins).where(eq(admins.id, sub)).limit(1);
      if (!row || !row.active) return null;
      const { passwordHash: _omit, ...admin } = row;
      return { kind: 'admin', id: admin.id, admin };
    }
    const [row] = await this.db.select().from(users).where(eq(users.id, sub)).limit(1);
    if (!row || row.status !== 'active') return null;
    const { passwordHash: _omit, ...user } = row;
    return { kind: 'user', id: user.id, user };
  }
}
