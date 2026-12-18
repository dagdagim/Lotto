import { Module } from '@nestjs/common';
import { APP_GUARD } from '@nestjs/core';
import { AuthenticationModule, type Duration } from '@nestjs/authentication';
import { DrizzleModule } from '@nestjs/drizzle';
import { ScheduleModule } from '@nestjs/schedule';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { join } from 'node:path';
import { AdminModule } from './admin/admin.module.js';
import { AuctionsModule } from './auctions/auctions.module.js';
import { AuthModule } from './auth/auth.module.js';
import { BiddingModule } from './bidding/bidding.module.js';
import { HealthController } from './health/health.controller.js';
import { BackupModule } from './backup/backup.module.js';
import { TelegramModule } from './telegram/telegram.module.js';
import { LifecycleModule } from './lifecycle/lifecycle.module.js';
import { NotificationsModule } from './notifications/notifications.module.js';
import { SupportModule } from './support/support.module.js';
import { UsersModule } from './users/users.module.js';
import { WalletModule } from './wallet/wallet.module.js';
import { WinnersModule } from './winners/winners.module.js';

@Module({
  imports: [
    DrizzleModule.forRootAsync({
      useFactory: async () => {
        const db = drizzle(process.env.DATABASE_URL!);
        // Schema is current before the first request is served. Serverless
        // hosts apply migrations as a release step instead (SKIP_MIGRATIONS=true).
        if (process.env.SKIP_MIGRATIONS !== 'true') {
          await migrate(db, { migrationsFolder: join(process.cwd(), 'drizzle') });
        }
        return { db };
      },
    }),
    AuthenticationModule.forRoot({
      accessToken: { key: process.env.JWT_SECRET!, ttl: (process.env.ACCESS_TOKEN_TTL ?? '14d') as Duration },
      refreshToken: false,
    }),
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 300 }]),
    ScheduleModule.forRoot(),
    AuthModule,
    UsersModule,
    AuctionsModule,
    WalletModule,
    BiddingModule,
    NotificationsModule,
    LifecycleModule,
    BackupModule,
    TelegramModule,
    WinnersModule,
    SupportModule,
    AdminModule,
  ],
  controllers: [HealthController],
  providers: [{ provide: APP_GUARD, useClass: ThrottlerGuard }],
})
export class AppModule {}
