import postgres from 'postgres';
import { config } from '../config';

export type Database = postgres.Sql<Record<string, unknown>>;

export const db = postgres(config.DATABASE_URL, {
  max: 10,
  idle_timeout: 30,
  connect_timeout: 10,
  ssl: config.PG_SSLMODE === 'disable' ? false : config.PG_SSLMODE,
  prepare: false,
  onnotice: () => {},
}) as unknown as Database;

export async function checkDatabase() {
  await db`select 1 as ready`;
}
