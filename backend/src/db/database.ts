import type { NodePgDatabase } from 'drizzle-orm/node-postgres';

/** The injected database type (`@InjectDrizzle() db: Database`). */
export type Database = NodePgDatabase;

/** A transaction handle; same query API as {@link Database}. */
export type Tx = Parameters<Parameters<Database['transaction']>[0]>[0];
