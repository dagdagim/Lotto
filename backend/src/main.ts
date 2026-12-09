import './env.js';
import { Logger, StandardSchemaValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { AppModule } from './app.module.js';

async function bootstrap() {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, { rawBody: true });
  app.setGlobalPrefix('v1');
  app.useGlobalPipes(new StandardSchemaValidationPipe());
  app.enableShutdownHooks();
  app.set('trust proxy', 1);

  const origins: (string | RegExp)[] = (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean);
  // `flutter run -d chrome` serves the app from a random localhost port.
  // Bearer tokens, not cookies, so this is safe to allow outside production.
  if (process.env.NODE_ENV !== 'production') origins.push(/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/);
  app.enableCors({
    origin: origins,
    allowedHeaders: ['Content-Type', 'Authorization', 'Idempotency-Key', 'X-Sandbox-Outcome'],
    methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
  });

  // Product photos (seeded and uploaded from the admin web).
  const uploads = join(process.cwd(), 'uploads');
  mkdirSync(uploads, { recursive: true });
  app.useStaticAssets(uploads, { prefix: '/uploads', maxAge: '7d' });

  const port = Number(process.env.PORT ?? 4000);
  await app.listen(port, '0.0.0.0');
  Logger.log(`Nati Lotto API on http://localhost:${port}/v1`, 'Bootstrap');
}

await bootstrap();
