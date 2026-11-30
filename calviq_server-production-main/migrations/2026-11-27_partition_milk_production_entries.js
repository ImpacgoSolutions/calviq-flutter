// Migration: yearly partitioning of milk_production_entries in every farm schema.
//
//   node migrations/2026-11-27_partition_milk_production_entries.js --env=test --status
//   node migrations/2026-11-27_partition_milk_production_entries.js --env=test --apply      [--schema=farm_x]
//   node migrations/2026-11-27_partition_milk_production_entries.js --env=test --rollback   [--schema=farm_x]
//   node migrations/2026-11-27_partition_milk_production_entries.js --env=test --drop-backup [--schema=farm_x]
//
// Without --env the PRODUCTION .env is used — only run that with explicit approval.
// --db=<name> overrides the database name (same server/credentials as the chosen env),
// e.g. --env=test --db=calviq_production. Any change to a database whose name
// contains "prod" also requires --confirm-production.
// Each farm is converted in its own transaction (all-or-nothing per farm).
const path = require('path');
const pg = require('pg');
const milk = require('../utils/partitioning/milk');

const arg = k => (process.argv.find(a => a.startsWith(`--${k}=`)) || '').split('=')[1];
const APP_ENV = (arg('env') || 'production').toLowerCase();
if (APP_ENV === 'production') require('dotenv').config({ path: path.join(__dirname, '..', '.env') });
else require('dotenv').config({ path: path.join(__dirname, '..', `.env.${APP_ENV}`), override: true });
const action = ['--apply', '--rollback', '--status', '--drop-backup'].find(a => process.argv.includes(a)) || '--status';

(async () => {
  const database = arg('db') || process.env.DB_NAME;
  if (!database) throw new Error('no database configured (set DB_NAME in the env file or pass --db=)');
  if (/prod/i.test(database) && action !== '--status' && !process.argv.includes('--confirm-production'))
    throw new Error(`${database} looks like production: add --confirm-production to ${action}`);
  const pool = new pg.Pool({ host: process.env.DB_HOST, port: +(process.env.DB_PORT || 5432), database, application_name: 'calviq milk partitioning migration', user: process.env.DB_USER,
    password: process.env.DB_PASSWORD, ssl: process.env.DB_SSL === 'false' ? false : { rejectUnauthorized: false }, max: 2 });
  const c = await pool.connect();
  try {
    const db = (await c.query('SELECT current_database() d')).rows[0].d;
    console.log(`database: ${db} (APP_ENV=${APP_ENV}) action: ${action}`);
    const only = arg('schema');
    const schemas = (await c.query(`SELECT DISTINCT schema_name FROM public.admins WHERE schema_name IS NOT NULL ORDER BY 1`)).rows
      .map(r => r.schema_name).filter(s => !only || s === only);
    for (const s of schemas) {
      let r;
      if (action === '--apply') r = await milk.convert(c, s);
      else if (action === '--rollback') r = await milk.rollback(c, s);
      else if (action === '--drop-backup') r = await milk.dropBackup(c, s);
      else r = await milk.status(c, s);
      console.log(JSON.stringify(r));
    }
  } finally {
    c.release();
    await pool.end();
  }
})().catch(e => { console.error('migration failed:', e.message); process.exit(1); });
