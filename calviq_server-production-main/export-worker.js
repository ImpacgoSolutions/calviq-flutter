// Standalone export worker (optional): keeps CSV/XLSX generation completely
// out of the API process. Run alongside the API with EXPORT_WORKER=external:
//   node export-worker.js --env=test        (uses .env.test)
//   node export-worker.js                   (production: .env)
// Several workers may run at once — jobs are claimed with SKIP LOCKED.
const path = require('path');
const pg = require('pg');

const APP_ENV = (process.env.APP_ENV || (process.argv.find(a => a.startsWith('--env=')) || '').slice(6) || 'production').toLowerCase();
if (APP_ENV === 'production') require('dotenv').config();
else require('dotenv').config({ path: path.join(__dirname, `.env.${APP_ENV}`), override: true });

for (const k of ['DB_HOST', 'DB_NAME', 'DB_USER', 'DB_PASSWORD']) {
  if (!process.env[k]) { console.error(`export-worker: ${k} is not set`); process.exit(1); }
}

const pool = new pg.Pool({
  user: process.env.DB_USER, host: process.env.DB_HOST, database: process.env.DB_NAME, password: process.env.DB_PASSWORD,
  port: parseInt(process.env.DB_PORT || '5432', 10),
  ssl: process.env.DB_SSL === 'false' ? false : { rejectUnauthorized: false },
  max: 6, idleTimeoutMillis: 30000, connectionTimeoutMillis: 10000,
});
pool.on('error', e => console.error('export-worker pool:', e.message));
pool.on('connect', c => c.on('error', e => console.error('export-worker client:', e.message)));

let messaging = null;
if (APP_ENV === 'production' && process.env.FIREBASE_SERVICE_ACCOUNT) {
  try {
    const admin = require('firebase-admin');
    admin.initializeApp({ credential: admin.credential.cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)) });
    messaging = admin.messaging();
  } catch (e) { console.error('export-worker firebase:', e.message); }
}

async function notify(job) {
  if (!job.user_id) return;
  const title = 'Export ready';
  const body = `${job.file_name} (${job.row_count} rows) is ready to download.`;
  const data = { type: 'export_ready', job_id: String(job.id) };
  try {
    const tokens = (await pool.query('SELECT fcm_token FROM user_fcm_tokens WHERE user_id = $1', [job.user_id])).rows.map(r => r.fcm_token);
    if (tokens.length && messaging) await messaging.sendEachForMulticast({ tokens, notification: { title, body }, data });
  } catch (e) { console.error('export push:', e.message); }
  await pool.query(`INSERT INTO notification_history (user_id, title, body, notification_type, data, status) VALUES ($1,$2,$3,'export_ready',$4,'sent')`,
    [job.user_id, title, body, data]).catch(e => console.error('export notification:', e.message));
}

const store = require('./utils/exports/store');
const runner = require('./utils/exports/runner');
(async () => {
  await store.ensureSchema(pool);
  const w = runner.startWorker(pool, { notify });
  setInterval(() => runner.cleanup(pool).catch(e => console.error('export cleanup:', e.message)), 3600e3);
  console.log(`📦 export worker started (APP_ENV=${APP_ENV}, concurrency=${runner.cfg().concurrency})`);
  const shutdown = async () => {
    w.stop();
    // let running exports finish (max 60 s); unfinished ones are re-queued by heartbeat recovery
    for (let i = 0; i < 60 && w.running > 0; i++) await new Promise(r => setTimeout(r, 1000));
    await pool.end().catch(() => {});
    process.exit(0);
  };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
})().catch(e => { console.error('export worker failed to start:', e.message); process.exit(1); });
