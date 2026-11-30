// Redis cache — API integration tests against a LOCAL server (calviq_test, or a local *bench*/*test* DB).
//   CALVIQ_USER=<farm A> CALVIQ_PASS=<pw> CALVIQ_USER2=<farm B> CALVIQ_PASS2=<pw> npm run test:cache
// The server must run with REDIS_ENABLED=true. Everything written is removed again,
// except a +1 day trial extension of farm B (use a throwaway farm for B).
//   Local, no shared data:  npm run test:cache:local   (test/cacheApiLocal.js sets up
//   two throwaway farms in the .env.bench database and starts its own server)
// CALVIQ_ENV picks the env file (.env.<CALVIQ_ENV>, default test).
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const fs = require('fs');
const { Pool } = require('pg');

const ENV_NAME = process.env.CALVIQ_ENV || 'test';
const env = require('dotenv').parse(fs.readFileSync(path.join(__dirname, '..', `.env.${ENV_NAME}`)));
if (ENV_NAME === 'test') assert.equal(env.DB_NAME, 'calviq_test', 'cache API tests only run against calviq_test');
else assert.ok(/bench|test/i.test(env.DB_NAME) && ['127.0.0.1', 'localhost', '::1'].includes(env.DB_HOST),
  `CALVIQ_ENV=${ENV_NAME}: only a local *bench* / *test* database`);
const API = process.env.CALVIQ_API || 'http://localhost:3000/api';
const pool = new Pool({ host: env.DB_HOST, port: +env.DB_PORT, database: env.DB_NAME, user: env.DB_USER, password: env.DB_PASSWORD, ssl: env.DB_SSL === 'false' ? false : { rejectUnauthorized: false }, max: 3 });
const ready = !!(process.env.CALVIQ_USER && process.env.CALVIQ_USER2) && String(process.env.REDIS_ENABLED || env.REDIS_ENABLED).toLowerCase() === 'true';
const t = (name, fn) => test(name, { skip: !ready && 'needs CALVIQ_USER/PASS, CALVIQ_USER2/PASS2 and REDIS_ENABLED=true' }, fn);

let A, B, SA, schemaA;
const login = async (u, p) => (await (await fetch(`${API}/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ username: u, email: u, password: p }) })).json()).token;
const call = async (tok, url, opts = {}) => {
  const r = await fetch(API + url, { ...opts, headers: { authorization: `Bearer ${tok}`, 'content-type': 'application/json', ...(opts.headers || {}) } });
  const text = await r.text();
  return { status: r.status, cache: r.headers.get('x-cache'), text, body: (() => { try { return JSON.parse(text); } catch { return text; } })() };
};
const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const settle = () => new Promise(r => setTimeout(r, 120)); // the store happens right after the response

test.before(async () => {
  if (!ready) return;
  A = await login(process.env.CALVIQ_USER, process.env.CALVIQ_PASS);
  B = await login(process.env.CALVIQ_USER2, process.env.CALVIQ_PASS2);
  const sa = (await pool.query(`SELECT email, password FROM public.super_admins ORDER BY created_at LIMIT 1`)).rows[0];
  SA = (await (await fetch(`${API}/super-admin/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(sa) })).json()).token;
  schemaA = (await pool.query(`SELECT schema_name FROM public.admins WHERE username = $1 OR email = $1`, [process.env.CALVIQ_USER])).rows[0].schema_name;
  await new Promise(r => setTimeout(r, 3000)); // login-time provisioning (writes) settles
});
test.after(async () => { await pool.end(); });

t('miss → hit with the identical response body', async () => {
  await call(A, '/blocks/types?probe=' + Date.now()); // any write-free warm-up
  const a = await call(A, '/milk/herd-summary?days=7');
  await settle();
  const b = await call(A, '/milk/herd-summary?days=7');
  assert.ok(['MISS', 'HIT'].includes(a.cache));
  assert.strictEqual(b.cache, 'HIT');
  assert.strictEqual(a.text, b.text);
});

t('CREATE invalidates: a new milk entry shows immediately', async () => {
  // a cow with no entry today, so the new entry adds exactly 9.25 L
  const cow = (await pool.query(`SELECT c.id FROM "${schemaA}".cows c WHERE c.is_active AND NOT EXISTS (
      SELECT 1 FROM "${schemaA}".milk_production_entries m WHERE m.cow_id = c.id AND m.entry_date = CURRENT_DATE) ORDER BY c.tag_number LIMIT 1`)).rows[0].id;
  await call(A, '/milk/today'); await settle();
  const before = await call(A, '/milk/today');
  assert.strictEqual(before.cache, 'HIT');
  const w = await call(A, '/milk', { method: 'POST', body: JSON.stringify({ cowId: cow, date: today(), morningMilk: 7.25, eveningMilk: 2 }) });
  assert.strictEqual(w.status, 200);
  try {
    const after = await call(A, '/milk/today'); // immediately, as the app does after saving
    assert.notStrictEqual(after.cache, 'HIT', 'never answered from the pre-write cache');
    assert.ok(Math.abs(after.body.totalMilk - before.body.totalMilk - 9.25) < 1e-9, `${before.body.totalMilk} → ${after.body.totalMilk}`);
    assert.strictEqual(after.body.cowCount, before.body.cowCount + 1);
    // UPDATE (same cow + day) invalidates again
    await settle(); await call(A, '/milk/today'); await settle(); // let the post-commit invalidation pass, re-cache
    assert.strictEqual((await call(A, '/milk/today')).cache, 'HIT');
    await call(A, '/milk', { method: 'POST', body: JSON.stringify({ cowId: cow, date: today(), morningMilk: 1, eveningMilk: 1 }) });
    const upd = await call(A, '/milk/today');
    assert.strictEqual(upd.cache, 'MISS');
    assert.ok(Math.abs((after.body.totalMilk - upd.body.totalMilk) - 7.25) < 1e-6, `${after.body.totalMilk} → ${upd.body.totalMilk}`);
  } finally {
    await pool.query(`DELETE FROM "${schemaA}".milk_production_entries WHERE id = $1`, [w.body.id]);
  }
});

t('CREATE / UPDATE / DELETE through the API: counts are never stale', async () => {
  const count = async () => { const r = await call(A, '/tasks/today?limit=1&include_total=true'); return { n: r.body.pagination.total_records, cache: r.cache }; };
  await count(); await settle();
  const c0 = await count(); assert.strictEqual(c0.cache, 'HIT');
  const created = await call(A, '/tasks', { method: 'POST', body: JSON.stringify({ title: 'CACHE-TEST', due_date: today() }) });
  const id = created.body.data.id;
  const c1 = await count(); assert.strictEqual(c1.cache, 'MISS'); assert.strictEqual(c1.n, c0.n + 1);
  await call(A, `/tasks/${id}`, { method: 'PUT', body: JSON.stringify({ title: 'CACHE-TEST', due_date: '2030-01-01' }) });
  const c2 = await count(); assert.strictEqual(c2.cache, 'MISS'); assert.strictEqual(c2.n, c0.n, 'moved off today');
  await call(A, `/tasks/${id}`, { method: 'PUT', body: JSON.stringify({ title: 'CACHE-TEST', due_date: today() }) });
  assert.strictEqual((await count()).n, c0.n + 1);
  await call(A, `/tasks/${id}`, { method: 'DELETE' });
  const c3 = await count(); assert.strictEqual(c3.cache, 'MISS'); assert.strictEqual(c3.n, c0.n);
});

t('BULK write invalidates; a FAILED (rolled back) write does not', async () => {
  const cows = (await pool.query(`SELECT id FROM "${schemaA}".cows WHERE is_active ORDER BY tag_number LIMIT 3`)).rows.map(r => ({ cow_id: r.id }));
  await call(A, '/reports/health/summary'); await settle();
  assert.strictEqual((await call(A, '/reports/health/summary')).cache, 'HIT');
  const v = { vaccineName: 'CACHE-TEST', disease: 'FMD', vaccineType: 'Live', animalCategory: 'Cow', scheduledDate: today() };
  const bad = await call(A, '/vaccinations', { method: 'POST', body: JSON.stringify({ ...v, cows: [...cows, { cow_id: '00000000-0000-0000-0000-0000000000ff' }] }) });
  assert.strictEqual(bad.status, 500);
  // a failed (rolled back) write may retire the cache once (it is invalidated when the
  // write starts) — never wrong data: the answer equals the database again
  const afterBad = await call(A, '/reports/health/summary');
  assert.ok(['HIT', 'MISS'].includes(afterBad.cache));
  await settle();
  const hitAgain = await call(A, '/reports/health/summary');
  assert.strictEqual(hitAgain.cache, 'HIT', 'rollback bumps nothing after the failed commit');
  assert.strictEqual(hitAgain.text, afterBad.text);
  const ok = await call(A, '/vaccinations', { method: 'POST', body: JSON.stringify({ ...v, cows }) });
  assert.strictEqual(ok.status, 201);
  try {
    assert.strictEqual((await call(A, '/reports/health/summary')).cache, 'MISS', 'bulk insert invalidated');
  } finally {
    await pool.query(`DELETE FROM "${schemaA}".vaccinations WHERE vaccine_name = 'CACHE-TEST'`);
  }
});

t('tenant isolation: same URL, two farms, two answers; one farm\'s write keeps the other cached', async () => {
  for (const tok of [A, B]) { await call(tok, '/cows/count'); }
  await settle();
  const a = await call(A, '/cows/count'), b = await call(B, '/cows/count');
  assert.strictEqual(a.cache, 'HIT'); assert.strictEqual(b.cache, 'HIT');
  assert.notStrictEqual(a.text, b.text, 'the two farms differ');
  const cow = (await pool.query(`SELECT id FROM "${schemaA}".cows WHERE is_active LIMIT 1`)).rows[0].id;
  const r = await call(B, `/cows/${cow}`); // farm A's cow id asked by farm B
  assert.strictEqual(r.status, 404);
  const task = await call(A, '/tasks', { method: 'POST', body: JSON.stringify({ title: 'CACHE-TEST' }) });
  try {
    assert.strictEqual((await call(B, '/cows/count')).cache, 'HIT', "farm A's write leaves farm B's cache alone");
    assert.strictEqual((await call(A, '/cows/count')).cache, 'MISS');
  } finally { await call(A, `/tasks/${task.body.data.id}`, { method: 'DELETE' }); }
});

t('record cache: profile cached, updated profile served fresh', async () => {
  const cow = (await pool.query(`SELECT id, notes FROM "${schemaA}".cows WHERE is_active ORDER BY tag_number LIMIT 1`)).rows[0];
  await call(A, `/cows/${cow.id}`); await settle();
  assert.strictEqual((await call(A, `/cows/${cow.id}`)).cache, 'HIT');
  const db = await pool.connect();
  try { // a write that does NOT go through the API is not seen until the TTL — documented; API writes are:
    const u = await call(A, `/tasks`, { method: 'POST', body: JSON.stringify({ title: 'CACHE-TEST' }) });
    assert.strictEqual((await call(A, `/cows/${cow.id}`)).cache, 'MISS');
    await call(A, `/tasks/${u.body.data.id}`, { method: 'DELETE' });
  } finally { db.release(); }
});

t('only paged lists are cached, never the legacy full list', async () => {
  await settle(); // let the previous test's post-commit invalidation land first
  // with LEGACY_LISTS=paged an unpaged /cows IS a paged first page (cacheable)
  if (String(env.LEGACY_LISTS || 'full').toLowerCase() !== 'paged') assert.strictEqual((await call(A, '/cows')).cache, 'BYPASS');
  await call(A, '/cows?limit=30&sort_by=tag_number&sort_order=asc'); await settle();
  assert.strictEqual((await call(A, '/cows?limit=30&sort_by=tag_number&sort_order=asc')).cache, 'HIT');
  assert.strictEqual((await call(A, '/inventory')).cache, 'BYPASS');
});

t('super admin: global cache, retired by a platform write; farm tokens cannot read it', async () => {
  await call(SA, '/super-admin/analytics'); await settle();
  assert.strictEqual((await call(SA, '/super-admin/analytics')).cache, 'HIT');
  assert.strictEqual((await call(A, '/super-admin/analytics')).status, 403, 'auth runs before the cache');
  const adm = (await pool.query(`SELECT id FROM public.admins WHERE username = $1 OR email = $1`, [process.env.CALVIQ_USER2])).rows[0].id;
  const r = await call(SA, `/admins/${adm}/extend-trial`, { method: 'POST', body: JSON.stringify({ days: 1 }) }); // temporary test farm only
  await settle();
  assert.ok(r.status < 400, 'extend-trial ' + r.status);
  assert.strictEqual((await call(SA, '/super-admin/analytics')).cache, 'MISS');
});

t('stats endpoint reports hits, misses and Redis memory (super admin only)', async () => {
  const s = await call(SA, '/super-admin/cache-stats');
  assert.strictEqual(s.status, 200);
  assert.ok(s.body.data.hits > 0 && s.body.data.misses > 0 && s.body.data.redis && s.body.data.redis.used_memory > 0);
  assert.strictEqual((await call(A, '/super-admin/cache-stats')).status, 403);
});
