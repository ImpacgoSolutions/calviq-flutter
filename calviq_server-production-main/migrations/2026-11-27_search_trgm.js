// Migration D2: pg_trgm search indexes in every farm schema (PERFORMANCE_AUDIT.md).
//
//   node migrations/2026-11-27_search_trgm.js --env=test --status
//   node migrations/2026-11-27_search_trgm.js --env=test --apply      [--schema=farm_x]
//   node migrations/2026-11-27_search_trgm.js --env=test --rollback   [--schema=farm_x] [--drop-extension]
//
// --apply creates the pg_trgm extension (schema `extensions`, where the other
// extensions live) if missing, then builds the indexes CONCURRENTLY (no write
// blocking). The server keeps new farms covered when SEARCH_TRGM=on.
// --db=<name> overrides the database; a database whose name contains "prod"
// also requires --confirm-production for --apply/--rollback.
const path = require('path');
const pg = require('pg');
const search = require('../utils/searchIndexes');

const arg = k => (process.argv.find(a => a.startsWith(`--${k}=`)) || '').split('=')[1];
const APP_ENV = (arg('env') || 'production').toLowerCase();
if (APP_ENV === 'production') require('dotenv').config({ path: path.join(__dirname, '..', '.env') });
else require('dotenv').config({ path: path.join(__dirname, '..', `.env.${APP_ENV}`), override: true });
const action = ['--apply', '--rollback', '--status'].find(a => process.argv.includes(a)) || '--status';

(async () => {
  const database = arg('db') || process.env.DB_NAME;
  if (!database) throw new Error('no database configured');
  if (/prod/i.test(database) && action !== '--status' && !process.argv.includes('--confirm-production'))
    throw new Error(`${database} looks like production: add --confirm-production to ${action}`);
  const c = new pg.Client({ host: process.env.DB_HOST, port: +(process.env.DB_PORT || 5432), database, user: process.env.DB_USER,
    password: process.env.DB_PASSWORD, ssl: process.env.DB_SSL === 'false' ? false : { rejectUnauthorized: false }, application_name: 'calviq search index migration' });
  await c.connect();
  try {
    console.log(`database: ${(await c.query('SELECT current_database() d')).rows[0].d} action: ${action}`);
    await c.query(`SET statement_timeout = 0`);
    if (action === '--apply') {
      const has = (await c.query(`SELECT 1 FROM pg_namespace WHERE nspname = 'extensions'`)).rows.length;
      await c.query(`CREATE EXTENSION IF NOT EXISTS pg_trgm${has ? ' SCHEMA extensions' : ''}`);
    }
    const only = arg('schema');
    const schemas = (await c.query(`SELECT DISTINCT schema_name FROM public.admins WHERE schema_name IS NOT NULL ORDER BY 1`)).rows
      .map(r => r.schema_name).filter(s => !only || s === only);
    for (const s of schemas) {
      const t = Date.now();
      const r = action === '--apply' ? await search.ensure(c, s) : action === '--rollback' ? await search.drop(c, s) : await search.status(c, s);
      console.log(JSON.stringify({ ...r, ms: Date.now() - t }));
    }
    if (action === '--rollback' && process.argv.includes('--drop-extension')) {
      await c.query(`DROP EXTENSION IF EXISTS pg_trgm`);
      console.log('pg_trgm extension dropped');
    }
  } finally {
    await c.end();
  }
})().catch(e => { console.error('migration failed:', e.message); process.exit(1); });
