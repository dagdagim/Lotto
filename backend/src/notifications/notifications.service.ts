import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, desc, eq } from 'drizzle-orm';
import { newId } from '../common/ids.js';
import { toNotificationDto } from '../common/dto.js';
import type { Database, Tx } from '../db/database.js';
import { deviceTokens, notifications, users } from '../db/schema.js';
import { PushDispatcher } from './push-dispatcher.js';

export type NewNotification = {
  userId: string;
  type: (typeof notifications.$inferInsert)['type'];
  title: string;
  body: string;
  auctionId?: string | null;
  ticketReference?: string | null;
};

@Injectable()
export class NotificationsService {
  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly push: PushDispatcher,
  ) {}

  /** Inserts in-app notifications; pass `tx` to write inside a transaction. */
  async notify(items: NewNotification[], tx: Database | Tx = this.db): Promise<void> {
    if (items.length === 0) return;
    await tx.insert(notifications).values(items.map((n) => ({ id: newId('ntf'), ...n })));
    // Phone pushes go out after the caller's transaction commits; see PushDispatcher.
    this.push.markPending();
  }

  async listForUser(userId: string) {
    const rows = await this.db
      .select()
      .from(notifications)
      .where(eq(notifications.userId, userId))
      .orderBy(desc(notifications.createdAt))
      .limit(100);
    return rows.map(toNotificationDto);
  }

  async markRead(userId: string, id: string) {
    const updated = await this.db
      .update(notifications)
      .set({ isRead: true })
      .where(and(eq(notifications.id, id), eq(notifications.userId, userId)))
      .returning({ id: notifications.id });
    if (updated.length === 0) throw new NotFoundException('Notification not found');
    return { read: true };
  }

  async markAllRead(userId: string) {
    await this.db.update(notifications).set({ isRead: true }).where(eq(notifications.userId, userId));
    return { read: true };
  }

  /** Forgets a device (sign-out), only if it belongs to this user. */
  async unregisterDevice(userId: string, token: string) {
    await this.db.delete(deviceTokens).where(and(eq(deviceTokens.token, token), eq(deviceTokens.userId, userId)));
    return { unregistered: true };
  }

  async registerDevice(userId: string, token: string, platform: string) {
    await this.db
      .insert(deviceTokens)
      .values({ token, userId, platform })
      .onConflictDoUpdate({ target: deviceTokens.token, set: { userId, platform } });
    return { registered: true };
  }

  /** Admin broadcast to every active customer. Returns how many were notified. */
  async broadcast(input: Omit<NewNotification, 'userId'>, userIds?: string[]): Promise<number> {
    const targets =
      userIds ??
      (await this.db.select({ id: users.id }).from(users).where(eq(users.status, 'active'))).map((u) => u.id);
    const unique = [...new Set(targets)];
    for (let i = 0; i < unique.length; i += 500) {
      await this.notify(unique.slice(i, i + 500).map((userId) => ({ ...input, userId })));
    }
    return unique.length;
  }
}
