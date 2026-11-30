// Integration tests for /api/exports against a server on calviq_test.
//   CALVIQ_API=http://localhost:3000/api CALVIQ_USER=<farm A> CALVIQ_PASS=<pw>
//   CALVIQ_USER2=<farm B with data> CALVIQ_PASS2=<pw>   npm run test:exports
// Uses .env.test for direct DB checks (counts, retry/expiry simulation). Never production.
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('path');
const fs = require('fs');
const os = require('os');
const ExcelJS = require('exceljs');
const env = require('dotenv').parse(fs.readFileSync(path.join(__dirname, '..', '.env.test')));
const { Pool } = require('pg');
const runner = require('../utils/exports/runner');
const store = require('../utils/exports/store');

const API = process.env.CALVIQ_API || 'http://localhost:3000/api';
const pool = new Pool({ host: env.DB_HOST, port: +env.DB_PORT, database: env.DB_NAME, user: env.DB_USER, password: env.DB_PASSWORD, ssl: env.DB_SSL === 'false' ? false : { rejectUnauthorized: false }, max: 3 });
assert.equal(env.DB_NAME, 'calviq_test', 'export API tests only run against calviq_test');

async function call(p, token, opts = {}) {
  const r = await fetch(API + p, { ...opts, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(opts.headers || {}) } });
  const buf = Buffer.from(await r.arrayBuffer());
  let body = null; try { body = JSON.parse(buf.toString()); } catch (_) {}
  return { status: r.status, body, buf, headers: r.headers };
}
const login = async (u, p) => (await call('/login', null, { method: 'POST', body: JSON.stringify({ username: u, password: p }) })).body?.token;
const post = (tok, b) => call('/exports', tok, { method: 'POST', body: JSON.stringify(b) });
async function waitDone(tok, id, ms = 180000) {
  const t0 = Date.now();
  for (;;) {
    const r = await call(`/exports/${id}`, tok);
    if (['completed', 'failed', 'cancelled'].includes(r.body?.data?.status)) return r.body.data;
    if (Date.now() - t0 > ms) throw new Error('export timed out');
    await new Promise(r => setTimeout(r, 1000));
  }
}

let A, B, adminA, schemaA, adminB, schemaB;
test.before(async () => {
  A = await login(process.env.CALVIQ_USER, process.env.CALVIQ_PASS);
  B = await login(process.env.CALVIQ_USER2, process.env.CALVIQ_PASS2);
  assert.ok(A && B, 'set CALVIQ_USER/PASS and CALVIQ_USER2/PASS2');
  const who = async u => (await pool.query(`SELECT id, schema_name FROM public.admins WHERE username = $1 OR email = $1`, [u])).rows[0];
  ({ id: adminA, schema_name: schemaA } = await who(process.env.CALVIQ_USER));
  ({ id: adminB, schema_name: schemaB } = await who(process.env.CALVIQ_USER2));
  // start clean: cancel anything still active for these farms
  await pool.query(`UPDATE public.export_jobs SET status='cancelled' WHERE admin_id = ANY($1) AND status IN ('queued','processing')`, [[adminA, adminB]]);
});
test.after(async () => { await pool.end(); });

test('catalogue lists the export types', async () => {
  const r = await call('/exports/types', A);
  assert.equal(r.status, 200);
  assert.ok(r.body.data.length >= 20);
  assert.ok(r.body.data.find(t => t.report_type === 'milk_entries'));
});

test('validation: unknown type, bad format, bad dates, unsupported filter, bad id → 400', async () => {
  for (const [b, code] of [
    [{ report_type: 'nope', format: 'csv' }, 'INVALID_EXPORT'],
    [{ report_type: 'finance', format: 'pdf' }, 'INVALID_EXPORT'],
    [{ report_type: 'finance', format: 'csv', start_date: '2026-02-30' }, 'INVALID_EXPORT'],
    [{ report_type: 'finance', format: 'csv', start_date: '2026-11-30', end_date: '2026-11-01' }, 'INVALID_EXPORT'],
    [{ report_type: 'finance', format: 'csv', filters: { password_hash: 'x' } }, 'INVALID_FILTER'],
    [{ report_type: 'milk_entries', format: 'csv', filters: { cow_id: "1' OR '1'='1" } }, 'INVALID_FILTER'],
  ]) {
    const r = await post(A, b);
    assert.equal(r.status, 400, JSON.stringify(b));
    assert.equal(r.body.code, code, JSON.stringify(b));
  }
  assert.equal((await call('/exports', null)).status, 401);
});

test('export data matches the database (CSV, date range) and the file is valid', async () => {
  const body = { report_type: 'finance', format: 'csv', start_date: '2025-01-01', end_date: '2026-12-31' };
  const r = await post(A, body);
  assert.ok([200, 202].includes(r.status));
  const done = await waitDone(A, r.body.data.job_id);
  assert.equal(done.status, 'completed', done.error);
  const expected = (await pool.query(`SELECT COUNT(*)::int n FROM "${schemaA}".finance_transactions WHERE admin_id=$1 AND transaction_date BETWEEN '2025-01-01' AND '2026-12-31'`, [adminA])).rows[0].n;
  assert.equal(done.row_count, expected);
  const dl = await call(`/exports/${done.job_id}/download`, A);
  assert.equal(dl.status, 200);
  assert.match(dl.headers.get('content-disposition'), /CalviQ_Finance_Report_2025-01-01_to_2026-12-31\.csv/);
  const lines = dl.buf.toString('utf8').replace(/^﻿/, '').split('\r\n').filter(Boolean);
  assert.equal(lines[0], 'Date,Type,Category,Description,Quantity,Unit,Amount,Auto Entry');
  assert.equal(lines.length - 1, expected);
  assert.equal(dl.headers.get('cache-control'), 'private, no-store');
  assert.ok(!JSON.stringify(done).includes(os.tmpdir()) && !('file_path' in done), 'no internal paths exposed');
});

test('XLSX export is a valid workbook with the right row count', async () => {
  const r = await post(A, { report_type: 'herd_cows', format: 'xlsx' });
  const done = await waitDone(A, r.body.data.job_id);
  assert.equal(done.status, 'completed', done.error);
  const dl = await call(`/exports/${done.job_id}/download`, A);
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.load(dl.buf);
  const ws = wb.worksheets[0];
  assert.equal(ws.getRow(1).getCell(1).value, 'Tag Number');
  assert.equal(ws.actualRowCount - 1, done.row_count);
  const expected = (await pool.query(`SELECT COUNT(*)::int n FROM "${schemaA}".cows WHERE admin_id=$1`, [adminA])).rows[0].n;
  assert.equal(done.row_count, expected);
});

test('tenant isolation: another farm cannot see, download or cancel the job', async () => {
  const r = await post(A, { report_type: 'tasks', format: 'csv' });
  const id = r.body.data.job_id;
  await waitDone(A, id);
  assert.equal((await call(`/exports/${id}`, B)).status, 404);
  assert.equal((await call(`/exports/${id}/download`, B)).status, 404);
  assert.equal((await call(`/exports/${id}`, B, { method: 'DELETE' })).status, 404);
  const list = await call('/exports?limit=100', B);
  assert.ok(!list.body.data.some(j => j.job_id === id), 'farm B history shows farm A job');
  assert.equal((await call(`/exports/${id}/download`, null)).status, 401);
  // job ran against farm A's own schema
  const row = (await pool.query(`SELECT admin_id, schema_name FROM public.export_jobs WHERE id=$1`, [id])).rows[0];
  assert.equal(row.admin_id, adminA); assert.equal(row.schema_name, schemaA);
});

test('duplicate submissions return the same job; at most 5 active per farm (429); cancel works', async () => {
  const big = { report_type: 'milk_entries', format: 'xlsx' };
  const [r1, r2] = await Promise.all([post(B, big), post(B, big)]);
  assert.equal(r1.body.data.job_id, r2.body.data.job_id, 'duplicate tap created two jobs');
  const ids = [r1.body.data.job_id];
  for (const t of ['treatments', 'vaccinations', 'feed_consumption', 'animal_timeline']) ids.push((await post(B, { report_type: t, format: 'xlsx' })).body.data.job_id);
  const sixth = await post(B, { report_type: 'finance', format: 'xlsx' });
  assert.equal(sixth.status, 429); assert.equal(sixth.body.code, 'TOO_MANY_EXPORTS');
  for (const id of ids) {
    const c = await call(`/exports/${id}`, B, { method: 'DELETE' });
    assert.ok([200, 409].includes(c.status));
  }
  const after = (await call(`/exports/${ids[0]}`, B)).body.data;
  assert.ok(['cancelled', 'completed'].includes(after.status));
});

test('failure handling: retry with backoff, then failed; stale jobs are recovered', async () => {
  const ins = await pool.query(`INSERT INTO public.export_jobs (admin_id, schema_name, user_id, report_type, format, dedupe_key, max_attempts)
                                VALUES ($1,$2,'test','not_a_report','csv','t-'||gen_random_uuid(),2) RETURNING *`, [adminA, schemaA]);
  let job = ins.rows[0];
  const claimed = await pool.query(`UPDATE public.export_jobs SET status='processing', attempts=attempts+1 WHERE id=$1 RETURNING *`, [job.id]);
  await assert.rejects(runner.runJob(pool, claimed.rows[0]));
  assert.equal(await store.fail(pool, claimed.rows[0], 'boom'), true);
  job = (await pool.query(`SELECT * FROM public.export_jobs WHERE id=$1`, [job.id])).rows[0];
  assert.equal(job.status, 'queued');
  assert.ok(new Date(job.next_run_at) - Date.now() > 20000, 'backoff applied');
  const second = (await pool.query(`UPDATE public.export_jobs SET status='processing', attempts=attempts+1 WHERE id=$1 RETURNING *`, [job.id])).rows[0];
  assert.equal(await store.fail(pool, second, 'boom again'), false);
  assert.equal((await pool.query(`SELECT status FROM public.export_jobs WHERE id=$1`, [job.id])).rows[0].status, 'failed');
  // worker crash: processing with an old heartbeat goes back to the queue
  const stale = (await pool.query(`INSERT INTO public.export_jobs (admin_id, schema_name, user_id, report_type, format, dedupe_key, status, heartbeat_at, attempts, next_run_at)
                                   VALUES ($1,$2,'test','tasks','csv','t-'||gen_random_uuid(),'processing', now()-interval '5 minutes', 1, now()+interval '1 day') RETURNING id`, [adminA, schemaA])).rows[0].id;
  await store.recoverStale(pool);
  assert.equal((await pool.query(`SELECT status FROM public.export_jobs WHERE id=$1`, [stale])).rows[0].status, 'queued');
  await pool.query(`DELETE FROM public.export_jobs WHERE id = ANY($1)`, [[job.id, stale]]);
});

test('retention: expired files are deleted and downloads then return 409', async () => {
  const r = await post(A, { report_type: 'dry_cows', format: 'csv' });
  const done = await waitDone(A, r.body.data.job_id);
  const fp = (await pool.query(`SELECT file_path FROM public.export_jobs WHERE id=$1`, [done.job_id])).rows[0].file_path;
  assert.ok(fs.existsSync(fp));
  await pool.query(`UPDATE public.export_jobs SET expires_at = now() - interval '1 minute' WHERE id=$1`, [done.job_id]);
  await runner.cleanup(pool, { log() {} });
  assert.ok(!fs.existsSync(fp), 'file not deleted');
  const dl = await call(`/exports/${done.job_id}/download`, A);
  assert.equal(dl.status, 409);
  assert.equal((await call(`/exports/${done.job_id}`, A)).body.data.status, 'expired');
});
