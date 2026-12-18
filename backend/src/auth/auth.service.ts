import { HttpStatus, Injectable, Logger } from '@nestjs/common';
import { PasswordHasher, TokenService } from '@nestjs/authentication';
import { InjectDrizzle } from '@nestjs/drizzle';
import { and, desc, eq, gt, isNull, sql } from 'drizzle-orm';
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import { appError, isUniqueViolation } from '../common/errors.js';
import { toUserDto } from '../common/dto.js';
import { newId } from '../common/ids.js';
import { normalizeEthiopianPhone } from '../common/phone.js';
import type { Database } from '../db/database.js';
import { otpChallenges, passwordResets, users, type UserRow } from '../db/schema.js';
import { OutboundMessages } from './outbound.js';
import { verifyInitData, type TelegramUser } from './telegram-init-data.js';
import type { Login, Register } from './auth.schemas.js';

const OTP_TTL_MS = 5 * 60 * 1000;
const OTP_MAX_ATTEMPTS = 5;
const RESET_TTL_MS = 30 * 60 * 1000;

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    @InjectDrizzle() private readonly db: Database,
    private readonly tokens: TokenService,
    private readonly hasher: PasswordHasher,
    private readonly outbound: OutboundMessages,
  ) {}

  private requirePhone(raw: string): string {
    const phone = normalizeEthiopianPhone(raw);
    if (!phone) {
      throw appError(HttpStatus.BAD_REQUEST, 'INVALID_PHONE', 'Enter a valid Ethiopian mobile number (+251 9X or +251 7X).');
    }
    return phone;
  }

  private hashOtp(phone: string, code: string): string {
    return createHmac('sha256', process.env.OTP_PEPPER ?? '').update(`${phone}:${code}`).digest('hex');
  }

  private async session(user: UserRow, method: string) {
    if (user.status !== 'active') {
      throw appError(HttpStatus.FORBIDDEN, 'ACCOUNT_SUSPENDED', 'This account is suspended.', {
        recoveryHint: 'Contact Nati Lotto Support to restore access.',
      });
    }
    const { accessToken, expiresIn } = await this.tokens.issue(user.id, { method });
    const { passwordHash: _omit, ...safe } = user;
    return { accessToken, expiresIn, user: toUserDto(safe) };
  }

  // ------------------------------------------------------------ Telegram Mini App

  /** The Telegram user a Mini App launch belongs to; 401 when it is forged or stale. */
  private telegramUser(initData: string): TelegramUser {
    const token = process.env.TELEGRAM_MINIAPP_BOT_TOKEN;
    if (!token) {
      throw appError(HttpStatus.NOT_IMPLEMENTED, 'TELEGRAM_NOT_CONFIGURED', 'Telegram sign-in is not configured.');
    }
    const user = verifyInitData(initData, token);
    if (!user) {
      throw appError(HttpStatus.UNAUTHORIZED, 'TELEGRAM_INVALID', 'Telegram could not confirm who you are.', {
        recoveryHint: 'Close the Mini App and open it again from the bot.',
      });
    }
    return user;
  }

  /** Signs in the member linked to this Telegram account; 404 when none is. */
  async telegramSignIn(initData: string) {
    const tg = this.telegramUser(initData);
    const [user] = await this.db.select().from(users).where(eq(users.telegramUserId, tg.id)).limit(1);
    if (!user) {
      throw appError(HttpStatus.NOT_FOUND, 'TELEGRAM_NOT_LINKED', 'This Telegram account is not linked yet.', {
        recoveryHint: 'Sign in once with your phone number; next time Telegram signs you in.',
      });
    }
    return this.session(user, 'telegram');
  }

  /**
   * Links the signed-in member to the Telegram account the Mini App runs in.
   * The person controls both, so a link to another member moves to this one.
   */
  async linkTelegram(userId: string, initData: string) {
    const tg = this.telegramUser(initData);
    await this.db.transaction(async (tx) => {
      await tx.update(users).set({ telegramUserId: null }).where(eq(users.telegramUserId, tg.id));
      await tx.update(users).set({ telegramUserId: tg.id }).where(eq(users.id, userId));
    });
    return { linked: true };
  }

  /** Signing out in the Mini App stops Telegram from signing this member in again. */
  async unlinkTelegram(userId: string) {
    await this.db.update(users).set({ telegramUserId: null }).where(eq(users.id, userId));
    return { linked: false };
  }

  async requestOtp(rawPhone: string) {
    const phone = this.requirePhone(rawPhone);
    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    await this.db.insert(otpChallenges).values({
      phoneE164: phone,
      codeHash: this.hashOtp(phone, code),
      expiresAt: new Date(Date.now() + OTP_TTL_MS),
    });
    try {
      // Neutral wording on purpose: SMSHub's content filter rejects texts that mention "Lotto"
      // as gambling, and carriers want the purpose and a do-not-share warning in OTP texts.
      await this.outbound.sendSms(
        phone,
        `Your Nati sign-in code is ${code}. It expires in 5 minutes. Do not share it with anyone.`,
      );
    } catch (error) {
      // The gateway's reason goes to the log; the member gets a clear, retryable error, not a 500.
      this.logger.error(`OTP SMS not sent: ${(error as Error).message}`);
      throw appError(HttpStatus.SERVICE_UNAVAILABLE, 'SMS_UNAVAILABLE', "We couldn't send the SMS code right now.", {
        recoveryHint: 'Try again in a few minutes, or sign in with email instead.',
      });
    }
    return {
      sent: true,
      phoneE164: phone,
      expiresInSeconds: OTP_TTL_MS / 1000,
      // Development convenience only: never returned when a real SMS gateway is used.
      ...(this.outbound.smsIsConsole && process.env.NODE_ENV !== 'production' ? { devCode: code } : {}),
    };
  }

  async verifyOtp(rawPhone: string, code: string) {
    const phone = this.requirePhone(rawPhone);
    const invalid = () =>
      appError(HttpStatus.UNAUTHORIZED, 'OTP_INVALID', 'Incorrect or expired verification code.', {
        recoveryHint: 'Request a new code and try again.',
      });

    const [challenge] = await this.db
      .select()
      .from(otpChallenges)
      .where(
        and(
          eq(otpChallenges.phoneE164, phone),
          isNull(otpChallenges.consumedAt),
          gt(otpChallenges.expiresAt, new Date()),
        ),
      )
      .orderBy(desc(otpChallenges.createdAt))
      .limit(1);
    if (!challenge || challenge.attempts >= OTP_MAX_ATTEMPTS) throw invalid();

    const expected = Buffer.from(challenge.codeHash, 'hex');
    const actual = Buffer.from(this.hashOtp(phone, code), 'hex');
    if (!timingSafeEqual(expected, actual)) {
      await this.db
        .update(otpChallenges)
        .set({ attempts: sql`${otpChallenges.attempts} + 1` })
        .where(eq(otpChallenges.id, challenge.id));
      throw invalid();
    }

    // Spend the code atomically: a concurrent second verify finds nothing.
    const spent = await this.db
      .update(otpChallenges)
      .set({ consumedAt: new Date() })
      .where(and(eq(otpChallenges.id, challenge.id), isNull(otpChallenges.consumedAt)))
      .returning({ id: otpChallenges.id });
    if (spent.length === 0) throw invalid();

    const [user] = await this.db
      .insert(users)
      .values({ id: newId('usr'), fullName: 'Nati Member', phoneE164: phone, phoneVerified: true })
      .onConflictDoUpdate({ target: users.phoneE164, set: { phoneVerified: true, lastSeenAt: new Date() } })
      .returning();
    return this.session(user, 'otp');
  }

  async register(input: Register) {
    const phone = this.requirePhone(input.phone);
    try {
      const [user] = await this.db
        .insert(users)
        .values({
          id: newId('usr'),
          fullName: input.fullName,
          phoneE164: phone,
          email: input.email,
          passwordHash: await this.hasher.hash(input.password),
        })
        .returning();
      return this.session(user, 'password');
    } catch (error) {
      if (isUniqueViolation(error)) {
        throw appError(HttpStatus.CONFLICT, 'ACCOUNT_EXISTS', 'An account with this email or phone already exists.', {
          recoveryHint: 'Sign in instead, or reset your password.',
        });
      }
      throw error;
    }
  }

  async login(input: Login) {
    const [found] = await this.db.select().from(users).where(eq(users.email, input.email)).limit(1);
    // verify() checks a dummy hash when there is no user, so timing reveals nothing.
    const valid = await this.hasher.verify(input.password, found?.passwordHash ?? undefined);
    if (!valid || !found) {
      throw appError(HttpStatus.UNAUTHORIZED, 'INVALID_CREDENTIALS', 'Invalid email or password.');
    }
    if (this.hasher.needsRehash(found.passwordHash!)) {
      await this.db
        .update(users)
        .set({ passwordHash: await this.hasher.hash(input.password) })
        .where(eq(users.id, found.id));
    }
    await this.db.update(users).set({ lastSeenAt: new Date() }).where(eq(users.id, found.id));
    return this.session(found, 'password');
  }

  /** Always answers the same, whether or not the email exists. */
  async requestPasswordReset(email: string) {
    const [user] = await this.db.select({ id: users.id }).from(users).where(eq(users.email, email)).limit(1);
    if (user) {
      const token = randomBytes(32).toString('base64url');
      await this.db.insert(passwordResets).values({
        tokenHash: createHash('sha256').update(token).digest('hex'),
        userId: user.id,
        expiresAt: new Date(Date.now() + RESET_TTL_MS),
      });
      await this.outbound.sendEmail(
        email,
        'Reset your Nati Lotto password',
        `Use this reset token within 30 minutes: ${token}`,
      );
    }
    return { sent: true };
  }

  async confirmPasswordReset(token: string, password: string) {
    const tokenHash = createHash('sha256').update(token).digest('hex');
    const [reset] = await this.db
      .update(passwordResets)
      .set({ usedAt: new Date() })
      .where(
        and(
          eq(passwordResets.tokenHash, tokenHash),
          isNull(passwordResets.usedAt),
          gt(passwordResets.expiresAt, new Date()),
        ),
      )
      .returning();
    if (!reset) {
      throw appError(HttpStatus.BAD_REQUEST, 'RESET_TOKEN_INVALID', 'This reset link is invalid or has expired.');
    }
    await this.db
      .update(users)
      .set({ passwordHash: await this.hasher.hash(password) })
      .where(eq(users.id, reset.userId));
    return { reset: true };
  }
}
