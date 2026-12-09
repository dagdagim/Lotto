/**
 * Applies pending migrations from ./drizzle and exits. Serverless hosts run with
 * SKIP_MIGRATIONS=true, so run this against production before deploying code
 * that needs a new schema:
 *
 *   DATABASE_URL=<unpooled url> npm run db:migrate
 */
import '../env.js';
import { drizzle } from 'drizzle-orm/node-postgres';
import { migrate } from 'drizzle-orm/node-postgres/migrator';
import { join } from 'node:path';

const db = drizzle(process.env.DATABASE_URL!);
await migrate(db, { migrationsFolder: join(process.cwd(), 'drizzle') });
await db.$client.end();
console.log('Migrations applied.');
