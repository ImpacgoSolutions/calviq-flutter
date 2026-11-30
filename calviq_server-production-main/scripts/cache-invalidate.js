// Invalidate cached API responses after data was changed OUTSIDE the API
// (manual SQL, data migrations, restores). API and cron writes invalidate automatically.
//
//   node scripts/cache-invalidate.js --env=test farm_impacgo      one farm
//   node scripts/cache-invalidate.js --env=test --global          super admin (global) entries
//   node scripts/cache-invalidate.js --env=test --all              every farm + global (new epoch)
//
// Uses the same REDIS_* settings as the server. Only increments counters: no SCAN,
// no FLUSHDB; old entries simply become unreachable and expire by their TTL.
const path = require('path');
const arg = k => (process.argv.find(a => a.startsWith(`--${k}=`)) || '').split('=')[1];
const APP_ENV = (arg('env') || 'production').toLowerCase();
require('dotenv').config({ path: path.join(__dirname, '..', APP_ENV === 'production' ? '.env' : `.env.${APP_ENV}`), override: true });

(async () => {
  const cache = require('../utils/cache');
  const cfg = cache.config();
  if (!cfg) { console.log('REDIS_ENABLED is not true for this environment: nothing is cached, nothing to do.'); return; }
  const { createClient } = require('redis');
  const c = createClient({ socket: { host: cfg.host, port: cfg.port, tls: cfg.tls, connectTimeout: 3000 }, password: cfg.password, database: cfg.db });
  await c.connect();
  try {
    if (process.argv.includes('--all')) {
      console.log('epoch →', await c.incr('calviq:v1:epoch'));
    } else if (process.argv.includes('--global')) {
      console.log('global generation →', await c.incr('calviq:v1:gen:global'));
    } else {
      const farms = process.argv.slice(2).filter(a => !a.startsWith('--'));
      if (!farms.length) throw new Error('give a farm schema (e.g. farm_impacgo), --global or --all');
      for (const f of farms) {
        if (!/^[A-Za-z0-9_]+$/.test(f)) throw new Error(`invalid schema name: ${f}`);
        console.log(`${f} generation →`, await c.incr(`calviq:v1:gen:${f}`));
      }
    }
  } finally { await c.quit(); }
})().catch(e => { console.error('cache-invalidate failed:', e.message); process.exit(1); });
