// Migration D1: per-farm daily milk summary (table + functions + trigger), PERFORMANCE_AUDIT.md.
//
//   node migrations/2026-11-27_milk_daily_summary.js --env=test --status
//   node migrations/2026-11-27_milk_daily_summary.js --env=test --apply     [--schema=farm_x]
//   node migrations/2026-11-27_milk_daily_summary.js --env=test --rollback  [--schema=farm_x]
//
// --apply builds the summary from the existing milk rows and attaches the trigger
// (milk writes for that farm wait a moment while it builds), then verifies it
// against the raw table. The API reads it only when MILK_SUMMARY=on.
// --db=<name> overrides the database; names containing "prod" need --confirm-production.
const path = require('path');
const pg = require('pg');
const milkSummary = require('../utils/milkSummary');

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
    password: process.env.DB_PASSWORD, ssl: process.env.DB_SSL === 'false' ? false : { rejectUnauthorized: false }, application_name: 'calviq milk summary migration' });
  await c.connect();
  try {
    console.log(`database: ${(await c.query('SELECT current_database() d')).rows[0].d} action: ${action}`);
    const only = arg('schema');
    const schemas = (await c.query(`SELECT DISTINCT schema_name FROM public.admins WHERE schema_name IS NOT NULL ORDER BY 1`)).rows
      .map(r => r.schema_name).filter(s => !only || s === only);
    for (const s of schemas) {
      const t = Date.now();
      let r;
      if (action === '--apply') { const e = await milkSummary.ensure(c, s); r = { ...e, verify: await milkSummary.verify(c, s) }; }
      else if (action === '--rollback') r = await milkSummary.drop(c, s);
      else r = await milkSummary.verify(c, s);
      console.log(JSON.stringify({ ...r, ms: Date.now() - t }));
    }
  } finally {
    await c.end();
  }
})().catch(e => { console.error('migration failed:', e.message); process.exit(1); });
