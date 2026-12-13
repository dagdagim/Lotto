/**
 * Entry point for serverless hosts (Vercel): builds the app once per instance
 * and hands each request to its Express handler. No `listen()`.
 *
 * There is no long-lived process for the 10 s @Interval, so the lifecycle pass
 * (open due auctions, settle closed ones, promote the Super Bid queue) runs
 * from incoming requests instead, at most once per LIFECYCLE_MIN_GAP_MS per
 * instance, in the background (QStash wake-ups are the primary trigger). Every
 * step locks the rows it changes, so concurrent instances are safe. Set
 * DISABLE_SCHEDULER=true so the in-process timer stays off.
 */
import './env.js';
import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NestExpressApplication } from '@nestjs/platform-express';
import { waitUntil } from '@vercel/functions';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { AppModule } from './app.module.js';
import { configureApp } from './app-setup.js';
import { LifecycleService } from './lifecycle/lifecycle.service.js';

type Handler = (req: IncomingMessage, res: ServerResponse) => void;

const LIFECYCLE_MIN_GAP_MS = 10_000;
const logger = new Logger('Serverless');

let handlerPromise: Promise<Handler> | undefined;
let lastLifecycleRun = 0;

async function createHandler(): Promise<Handler> {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, { rawBody: true });
  configureApp(app, { serveUploads: false });

  const lifecycle = app.get(LifecycleService);
  app.use((_req: unknown, _res: unknown, next: () => void) => {
    const now = Date.now();
    if (now - lastLifecycleRun >= LIFECYCLE_MIN_GAP_MS) {
      lastLifecycleRun = now;
      // A backup only: QStash wake-ups run the pass at every open, close and
      // reminder time, and bidding checks closesAt itself. Awaiting it here put
      // half a dozen database round trips in front of nearly every response, so
      // it runs alongside the request; waitUntil keeps the instance alive until
      // it finishes.
      waitUntil(lifecycle.runOnce().catch((error: unknown) => logger.error('Lifecycle pass failed', error as Error)));
    }
    next();
  });

  await app.init();
  return app.getHttpAdapter().getInstance() as Handler;
}

export default async function handler(req: IncomingMessage, res: ServerResponse): Promise<void> {
  handlerPromise ??= createHandler().catch((error: unknown) => {
    handlerPromise = undefined; // retry the bootstrap on the next request
    throw error;
  });
  const app = await handlerPromise;
  app(req, res);
}
