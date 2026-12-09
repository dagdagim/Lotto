import { StandardSchemaValidationPipe } from '@nestjs/common';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { mkdirSync } from 'node:fs';
import { join } from 'node:path';

/** Configuration shared by the long-running server (main.ts) and serverless.ts. */
export function configureApp(app: NestExpressApplication, { serveUploads }: { serveUploads: boolean }): void {
  app.setGlobalPrefix('v1');
  app.useGlobalPipes(new StandardSchemaValidationPipe());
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

  // Product photos (seeded and uploaded from the admin web). On Vercel the
  // seeded ones are static files in public/ and new uploads go to Vercel Blob.
  if (serveUploads) {
    const uploads = join(process.cwd(), 'uploads');
    mkdirSync(uploads, { recursive: true });
    app.useStaticAssets(uploads, { prefix: '/uploads', maxAge: '7d' });
  }
}
