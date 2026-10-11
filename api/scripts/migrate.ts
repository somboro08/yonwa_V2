import { readdir, readFile } from 'node:fs/promises';
import { resolve, join } from 'node:path';
import { db } from '../src/lib/database';

const directory = resolve(import.meta.dir, '../db/migrations');
await db`create table if not exists yonwa_schema_migrations(version text primary key, applied_at timestamptz not null default now())`;
await db.begin(async (tx) => {
  await tx`select pg_advisory_xact_lock(7845221901)`;
  const applied = new Set((await tx`select version from yonwa_schema_migrations`).map((row) => String(row.version)));
  const files = (await readdir(directory)).filter((name) => /^\d+_[a-z0-9_-]+\.sql$/i.test(name)).sort();
  for (const file of files) {
    const version = file.split('_')[0]!;
    if (applied.has(version)) continue;
    const sql = await readFile(join(directory, file), 'utf8');
    console.log(`Applying ${file}`);
    await tx.unsafe(sql);
    await tx`insert into yonwa_schema_migrations(version) values(${version})`;
  }
});
await db.end();
