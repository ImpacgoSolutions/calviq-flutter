// utils/idempotency.js — LOCAL database only (.env.bench); skipped without it.
//   node --test test/idempotency.local.test.js
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');
const express = require('express');
const jwt = require('jsonwebtoken');
const { Pool } = require('pg');
const { createIdempotencyMiddleware, TABLE } = require('../utils/idempotency');

const envFile = path.join(__dirname, '..', '.env.bench');
const env = fs.existsSync(envFile) ? require('dotenv').parse(fs.readFileSync(envFile)) : {};
const local = ['127.0.0.1', 'localhost', '::1'].includes(env.DB_HOST) && /bench|test/i.test(env.DB_NAME || '');
const SECRET = 'idempotency-test-secret';
let pool, server, base, mw;
const runs = {}; // how often each route handler really executed, per marker

const tok = (admin, user) => jwt.sign({ admin_id: admin, userId: user, role: 'admin' }, SECRET);
const A = tok('farm-a', 'u1'), B = tok('farm-b', 'u2');
const key = () => 'k_' + crypto.randomBytes(9).toString('hex');
const call = async (method, url, { token = A, idem, body } = {}) => {
  const headers = { 'content-type': 'application/json' };
  if (token) headers.authorization = 'Bearer ' + token;
  if (idem) headers['idempotency-key'] = idem;
  const r = await fetch(base + url, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const text = await r.text();
  return { status: r.status, replayed: r.headers.get('idempotent-replayed'), text, body: (() => { try { return JSON.parse(text); } catch { return text; } })() };
};

test.before(async () => {
  if (!local) return;
  pool = new Pool({ host: env.DB_HOST, port: +env.DB_PORT, database: env.DB_NAME, user: env.DB_USER, password: env.DB_PASSWORD, ssl: false, max: 5 });
  mw = createIdempotencyMiddleware({ pool, secret: SECRET, log: { error: () => {} } });
  await mw.ready();
  await pool.query(`DELETE FROM ${TABLE} WHERE scope LIKE 'farm-%'`);
  const app = express();
  app.use(express.json());
  app.use(mw);
  app.post('/api/things', (req, res) => { const m = req.body.m; runs[m] = (runs[m] || 0) + 1; res.status(201).json({ success: true, id: crypto.randomUUID(), m }); });
  app.post('/api/slow', async (req, res) => { const m = req.body.m; runs[m] = (runs[m] || 0) + 1; await new Promise(r => setTimeout(r, 400)); res.json({ success: true, m }); });
  app.post('/api/fail', (req, res) => { const m = req.body.m; runs[m] = (runs[m] || 0) + 1; res.status(runs[m] === 1 ? 500 : 200).json({ success: runs[m] !== 1, m }); });
  app.post('/api/invalid', (req, res) => { const m = req.body.m; runs[m] = (runs[m] || 0) + 1; res.status(400).json({ success: false, message: 'bad input' }); });
  app.delete('/api/things/:id', (req, res) => { runs[req.params.id] = (runs[req.params.id] || 0) + 1; res.json({ success: true }); });
  await new Promise(r => { server = app.listen(0, '127.0.0.1', r); });
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(async () => {
  if (!local) return;
  mw.stop();
  await new Promise(r => server.close(r));
  await pool.query(`DELETE FROM ${TABLE} WHERE scope LIKE 'farm-%'`);
  await pool.end();
});
const t = (name, fn) => test(name, { skip: !local && 'needs a local .env.bench database' }, fn);
const settle = () => new Promise(r => setTimeout(r, 60)); // the response is stored on 'finish'

t('without the header every request runs (unchanged behaviour)', async () => {
  await call('POST', '/api/things', { body: { m: 'plain' } });
  await call('POST', '/api/things', { body: { m: 'plain' } });
  assert.strictEqual(runs.plain, 2);
});

t('same key twice: runs once, the replay returns the identical response', async () => {
  const k = key();
  const a = await call('POST', '/api/things', { idem: k, body: { m: 'once' } });
  await settle();
  const b = await call('POST', '/api/things', { idem: k, body: { m: 'once' } });
  assert.strictEqual(runs.once, 1);
  assert.strictEqual(a.status, 201); assert.strictEqual(b.status, 201);
  assert.strictEqual(b.text, a.text, 'same id as the first response');
  assert.strictEqual(b.replayed, 'true'); assert.strictEqual(a.replayed, null);
});

t('keys are per account: the same key from another account runs separately', async () => {
  const k = key();
  await call('POST', '/api/things', { idem: k, token: A, body: { m: 'scoped' } });
  await settle();
  const b = await call('POST', '/api/things', { idem: k, token: B, body: { m: 'scoped' } });
  assert.strictEqual(runs.scoped, 2);
  assert.strictEqual(b.replayed, null);
});

t('same key for a different request is rejected (422)', async () => {
  const k = key();
  await call('POST', '/api/things', { idem: k, body: { m: 'reuse' } });
  await settle();
  const r = await call('DELETE', '/api/things/x1', { idem: k });
  assert.strictEqual(r.status, 422);
  assert.strictEqual(r.body.code, 'IDEMPOTENCY_KEY_REUSED');
  assert.strictEqual(runs.x1, undefined);
});

t('same key while the first is still running: 409 in progress, later a replay', async () => {
  const k = key();
  const first = call('POST', '/api/slow', { idem: k, body: { m: 'slow' } });
  await new Promise(r => setTimeout(r, 100));
  const second = await call('POST', '/api/slow', { idem: k, body: { m: 'slow' } });
  assert.strictEqual(second.status, 409);
  assert.strictEqual(second.body.code, 'IDEMPOTENCY_IN_PROGRESS');
  const a = await first; await settle();
  const third = await call('POST', '/api/slow', { idem: k, body: { m: 'slow' } });
  assert.strictEqual(runs.slow, 1);
  assert.strictEqual(third.text, a.text); assert.strictEqual(third.replayed, 'true');
});

t('a 5xx is not stored: the same key can be retried and then runs', async () => {
  const k = key();
  const a = await call('POST', '/api/fail', { idem: k, body: { m: 'flaky' } });
  assert.strictEqual(a.status, 500);
  await settle();
  const b = await call('POST', '/api/fail', { idem: k, body: { m: 'flaky' } });
  assert.strictEqual(b.status, 200); assert.strictEqual(runs.flaky, 2);
  await settle();
  const c = await call('POST', '/api/fail', { idem: k, body: { m: 'flaky' } });
  assert.strictEqual(c.replayed, 'true'); assert.strictEqual(runs.flaky, 2);
});

t('a 4xx is stored (the same invalid action is not re-run)', async () => {
  const k = key();
  await call('POST', '/api/invalid', { idem: k, body: { m: 'bad' } }); await settle();
  const b = await call('POST', '/api/invalid', { idem: k, body: { m: 'bad' } });
  assert.strictEqual(b.status, 400); assert.strictEqual(b.replayed, 'true'); assert.strictEqual(runs.bad, 1);
});

t('an invalid key is rejected; an invalid token passes through to the route', async () => {
  const r = await call('POST', '/api/things', { idem: 'bad key!', body: { m: 'k' } });
  assert.strictEqual(r.status, 400); assert.strictEqual(r.body.code, 'IDEMPOTENCY_KEY_INVALID');
  const k = key();
  await call('POST', '/api/things', { idem: k, token: 'not-a-jwt', body: { m: 'notoken' } });
  await call('POST', '/api/things', { idem: k, token: 'not-a-jwt', body: { m: 'notoken' } });
  assert.strictEqual(runs.notoken, 2, 'no account scope → no idempotency (the real routes answer 401)');
});
