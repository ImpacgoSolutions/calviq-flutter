'use strict';
// Runs test/cache.api.test.js fully LOCAL — no shared test database, no real logins.
//
//   npm run test:cache:local          (uses .env.bench: local PostgreSQL + local Redis)
//
// 1. In the .env.bench database it creates (once) two throwaway farms, cacheapi_a and
//    cacheapi_b, through the normal admin-provisioning trigger, plus a local super admin.
//    Fresh random passwords are set on every run (never printed, never stored).
// 2. Seeds a few blocks and cows (farm A 30 cows, farm B 5) if they are missing.
// 3. Starts the real API (node server.js --env=bench, REDIS_ENABLED=true) on BENCH_PORT,
//    runs the API tests against it, stops it, and exits with the tests' exit code.
// SAFETY: refuses unless DB_HOST / REDIS_HOST are localhost and DB_NAME contains bench/test.
const { spawn } = require('child_process');
const crypto = require('crypto');
const path = require('path');
const ROOT = path.join(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env.bench'), quiet: true });
const { Pool } = require('pg');
const bcrypt = require('bcrypt');

const E = process.env;
const LOCAL = ['127.0.0.1', 'localhost', '::1'];
if (!LOCAL.includes(E.DB_HOST) || !/bench|test/i.test(E.DB_NAME || '') || !LOCAL.includes(E.REDIS_HOST || '127.0.0.1')) {
  console.error('Refusing: .env.bench must point at a local *bench*/*test* database and local Redis'); process.exit(2);
}
const PORT = Number(E.BENCH_PORT) || 3100;
const pool = new Pool({ host: E.DB_HOST, port: +E.DB_PORT, database: E.DB_NAME, user: E.DB_USER, password: E.DB_PASSWORD, ssl: false, max: 2 });
const q = (sql, p) => pool.query(sql, p).then(r => r.rows);
const pw = () => crypto.randomBytes(12).toString('base64url');

async function farm(name, cows) {
  const pass = pw(), hash = await bcrypt.hash(pass, 10);
  let [a] = await q(`SELECT id, schema_name FROM public.admins WHERE username = $1`, [name]);
  if (!a) {
    [a] = await q(`INSERT INTO public.admins (first_name, last_name, username, email, password_hash, organization_name, plan_type)
                   VALUES ($1, 'cacheapi', $1, $2, $3, 'Cache API test (throwaway)', 'trial') RETURNING id, schema_name`,
                  [name, `${name}@bench.local`, hash]);
  } else {
    await q(`UPDATE public.admins SET password_hash = $2, is_active = true, deleted_at = NULL,
                    trial_expiry = GREATEST(COALESCE(trial_expiry, now()), now() + interval '15 days') WHERE id = $1`, [a.id, hash]);
  }
  const S = `"${a.schema_name}"`;
  const [{ n }] = await q(`SELECT COUNT(*)::int n FROM ${S}.cows`);
  if (n < cows) {
    await q(`INSERT INTO ${S}.blocks (block_name, block_type, capacity, admin_id, is_active)
             SELECT 'Block ' || g, 'General', 50, $1, true FROM generate_series(1, 3) g
             WHERE NOT EXISTS (SELECT 1 FROM ${S}.blocks)`, [a.id]);
    await q(`INSERT INTO ${S}.cows (tag_number, breed, status, block_id, is_active, admin_id)
             SELECT 'CT-' || lpad(g::text, 4, '0'), 'HF', 'Lactating',
                    (SELECT id FROM ${S}.blocks ORDER BY block_name LIMIT 1), true, $1
             FROM generate_series($2::int + 1, $3::int) g`, [a.id, n, cows]);
  }
  return { user: name, pass };
}

// Refuse when something already listens on the port: on Windows a second server can start on
// the same port without an error, and requests would silently go to the old process.
function portFree(port) {
  return new Promise(res => {
    const s = require('net').connect({ host: '127.0.0.1', port }, () => { s.destroy(); res(false); });
    s.on('error', () => res(true));
  });
}
async function assertPortFree(port) {
  if (!(await portFree(port))) throw new Error(`port ${port} is already in use by another process: stop it (or set BENCH_PORT) and run again`);
}

function startApi() {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, ['server.js', '--env=bench'], {
      cwd: ROOT, env: { ...process.env, APP_ENV: 'bench', PORT: String(PORT), REDIS_ENABLED: 'true' }, stdio: ['ignore', 'pipe', 'pipe'],
    });
    let buf = '', done = false;
    const onData = d => {
      if (done) return;
      buf += d.toString();
      if (/Redis unavailable/.test(buf)) { done = true; child.kill(); reject(new Error('Redis unavailable — check REDIS_* in .env.bench')); }
      if (/Server is running on port/.test(buf) && /Redis connected/.test(buf) && /All migrations completed/.test(buf)) { done = true; setTimeout(() => resolve(child), 1500); }
      if (buf.length > 200000) buf = buf.slice(-20000);
    };
    child.stdout.on('data', onData); child.stderr.on('data', onData);
    child.on('exit', c => { if (!done) { done = true; reject(new Error(`API exited (${c}):\n${buf.slice(-2000)}`)); } });
    setTimeout(() => { if (!done) { done = true; child.kill(); reject(new Error('API start timeout')); } }, 300000);
  });
}

(async () => {
  const A = await farm('cacheapi_a', 30);
  const B = await farm('cacheapi_b', 5);
  // local super admin (super_admins.password is compared in plain text by the API)
  const saPass = pw();
  await q(`DELETE FROM public.super_admins WHERE email = 'cacheapi-sa@bench.local'`);
  await q(`INSERT INTO public.super_admins (id, name, email, password, created_at)
           VALUES (gen_random_uuid(), 'Cache API test', 'cacheapi-sa@bench.local', $1, '2000-01-01')`, [saPass]); // oldest → picked by the test
  await pool.end();

  await assertPortFree(PORT);
  const api = await startApi();
  let code = 1;
  try {
    code = await new Promise(res => {
      const t = spawn(process.execPath, ['--test', '--test-reporter=spec', 'test/cache.api.test.js'], {
        cwd: ROOT, stdio: 'inherit',
        env: { ...process.env, CALVIQ_ENV: 'bench', CALVIQ_API: `http://127.0.0.1:${PORT}/api`, REDIS_ENABLED: 'true',
               CALVIQ_USER: A.user, CALVIQ_PASS: A.pass, CALVIQ_USER2: B.user, CALVIQ_PASS2: B.pass },
      });
      t.on('exit', c => res(c ?? 1));
    });
  } finally {
    await new Promise(r => { api.once('exit', r); api.kill(); setTimeout(r, 5000); });
  }
  process.exit(code);
})().catch(e => { console.error('cache API local run failed:', e.message); process.exit(1); });
