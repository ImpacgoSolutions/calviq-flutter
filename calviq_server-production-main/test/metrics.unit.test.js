// Unit tests for utils/metrics.js (no database: fake pool, tiny Express app).
const test = require('node:test');
const assert = require('node:assert');
const http = require('http');
const express = require('express');
const metrics = require('../utils/metrics');

const get = (base, p) => new Promise((res, rej) => http.get(base + p, r => { r.resume(); r.on('end', () => res(r.statusCode)); }).on('error', rej));

test('SQL fingerprint removes every literal value', () => {
  const fp = metrics.fingerprint(`SELECT * FROM cows WHERE tag_number = 'P-0042' AND age > 3 AND notes = 'it''s secret'\n  AND id = $1 LIMIT 50`);
  assert.strictEqual(fp, 'SELECT * FROM cows WHERE tag_number = ? AND age > ? AND notes = ? AND id = $? LIMIT ?');
  assert.ok(!/P-0042|secret|42/.test(fp));
});

test('route patterns, percentiles, 4xx/5xx and slow-query attribution', async () => {
  metrics.reset();
  process.env.SLOW_QUERY_MS = '30';
  const app = express();
  app.use(metrics.requestMiddleware);
  app.get('/api/cows/:id', (req, res) => setTimeout(() => res.json({ ok: true }), Number(req.query.d || 1)));
  app.get('/api/fail', (req, res) => res.status(500).json({}));
  app.get('/api/slow', async (req, res) => { await new Promise(r => setTimeout(r, 40)); metrics.recordQuery("SELECT * FROM milk WHERE cow = 'X1'", 45); res.json({}); });
  const srv = await new Promise(r => { const s = app.listen(0, () => r(s)); });
  const base = `http://127.0.0.1:${srv.address().port}`;
  for (let i = 1; i <= 20; i++) await get(base, `/api/cows/abc${i}?d=${i}&token=SECRET`);
  await get(base, '/api/fail'); await get(base, '/api/nope'); await get(base, '/api/slow');
  srv.close();
  const s = metrics.snapshot();
  const cows = s.api.busiest_routes.find(r => r.route === 'GET /api/cows/:id');
  assert.ok(cows, 'grouped by route pattern, not by id');
  assert.strictEqual(cows.count, 20);
  assert.ok(cows.window.p50 >= 5 && cows.window.p95 >= cows.window.p50 && cows.window.max >= 19);
  assert.ok(!JSON.stringify(s).includes('SECRET') && !JSON.stringify(s).includes('abc1'), 'no ids, query strings or tokens recorded');
  assert.strictEqual(s.api.failing_routes[0].route, 'GET /api/fail');
  assert.ok(s.api.busiest_routes.some(r => r.route === 'GET (unmatched)' && r.errors_4xx === 1));
  assert.strictEqual(s.db.slow_queries.length, 1);
  assert.strictEqual(s.db.slow_queries[0].route, 'GET /api/slow');
  assert.ok(!s.db.slow_queries[0].sql.includes('X1'));
  delete process.env.SLOW_QUERY_MS;
});

test('instrumented pool: times queries, counts connection waits, leaves callbacks alone', async () => {
  metrics.reset();
  let waiting = 0;
  const fake = {
    options: { max: 2 }, totalCount: 2, idleCount: 0,
    get waitingCount() { return waiting; },
    query: (sql, params, cb) => (typeof cb === 'function' ? cb(null, { rows: [] }) : new Promise(r => setTimeout(() => r({ rows: [], rowCount: 0 }), 5))),
    connect: () => new Promise(r => setTimeout(() => r({}), 10)),
  };
  metrics.instrumentPool(fake);
  await fake.query('SELECT 1');
  await fake.query('SELECT 2', []);
  let cbCalled = false; fake.query('SELECT 3', [], () => { cbCalled = true; });
  waiting = 3; await fake.connect(); waiting = 0;
  const s = metrics.snapshot();
  assert.strictEqual(s.db.statements, 2, 'promise queries timed; callback query untouched');
  assert.ok(cbCalled);
  assert.strictEqual(s.pool.acquires_that_waited, 1);
  assert.strictEqual(s.pool.max_waiting_seen, 3);
  assert.ok(s.pool.acquire.p50 >= 9);
  assert.ok(s.process.rss_mb > 0 && s.process.event_loop_delay_ms.p99 >= 0);
});
