import { HttpStatus, Injectable, NotFoundException } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { eq } from 'drizzle-orm';
import { appError, isUniqueViolation } from '../common/errors.js';
import { toUserDto } from '../common/dto.js';
import type { Database } from '../db/database.js';
import { deviceTokens, users } from '../db/schema.js';

type UpdateMe = {
  fullName?: string;
  city?: string;
  email?: string;
  winnerPublicConsent?: boolean;
  notificationPreferences?: Partial<{
    bidStatusAlerts: boolean;
    closingSoonAlerts: boolean;
    winnerAnnouncements: boolean;
    paymentAndDelivery: boolean;
  }>;
};

@Injectable()
export class UsersService {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  async getMe(id: string) {
    const [row] = await this.db.select().from(users).where(eq(users.id, id)).limit(1);
    if (!row) throw new NotFoundException('User not found');
    const { passwordHash: _omit, ...safe } = row;
    return toUserDto(safe);
  }

  async updateMe(id: string, input: UpdateMe) {
    const prefs = input.notificationPreferences ?? {};
    const changes = {
      fullName: input.fullName,
      city: input.city,
      email: input.email,
      winnerPublicConsent: input.winnerPublicConsent,
      notifyBidStatus: prefs.bidStatusAlerts,
      notifyClosingSoon: prefs.closingSoonAlerts,
      notifyWinners: prefs.winnerAnnouncements,
      notifyPayments: prefs.paymentAndDelivery,
    };
    const set = Object.fromEntries(Object.entries(changes).filter(([, v]) => v !== undefined));
    if (Object.keys(set).length > 0) {
      try {
        await this.db.update(users).set(set).where(eq(users.id, id));
      } catch (error) {
        if (isUniqueViolation(error)) {
          throw appError(HttpStatus.CONFLICT, 'EMAIL_TAKEN', 'That email is already used by another account.');
        }
        throw error;
      }
    }
    return this.getMe(id);
  }

  /**
   * Soft delete: personal data is anonymised, while tickets, payments and
   * bids stay for settlement and audit.
   */
  async deleteMe(id: string) {
    await this.db.transaction(async (tx) => {
      await tx
        .update(users)
        .set({
          status: 'deleted',
          fullName: 'Deleted member',
          email: null,
          passwordHash: null,
          phoneE164: `deleted:${id}`,
          winnerPublicConsent: false,
        })
        .where(eq(users.id, id));
      await tx.delete(deviceTokens).where(eq(deviceTokens.userId, id));
    });
  }
}
