// Cache layer tests (utils/cache.js + tenantDb invalidation hook).
// Uses the LOCAL test Redis from .env.test (REDIS_*). Skipped if Redis is not enabled there.
// Each run uses its own random farm names, so it never touches real cache entries.
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const fs = require('fs');
const http = require('http');
const { execFileSync } = require('child_process');
const express = require('express');

const env = require('dotenv').parse(fs.readFileSync(path.join(__dirname, '..', '.env.test')));
const ENABLED = String(env.REDIS_ENABLED).toLowerCase() === 'true';
const cache = require('../utils/cache');
const { createGetClientDb } = require('../utils/tenantDb');

const run = `t${Date.now().toString(36)}`;
const farmA = `farm_${run}_a`, farmB = `farm_${run}_b`;
let server, base, calls = 0, size = 10, status = 200;

function get(p, schema) {
  return new Promise((resolve, reject) => {
    http.get(base + p, { headers: { 'x-test-schema': schema } }, res => {
      let b = ''; res.on('data', c => (b += c)); res.on('end', () => resolve({ status: res.statusCode, cache: res.headers['x-cache'], body: b }));
    }).on('error', reject);
  });
}

test.before(async () => {
  if (!ENABLED) return;
  await cache.init(cache.config(env));
  const app = express();
  app.use((req, _res, next) => { req.schema_name = req.headers['x-test-schema']; next(); }); // stands in for verifyToken
  const handler = (req, res) => {
    calls++;
    if (status !== 200) return res.status(status).json({ message: 'no' });
    res.json({ farm: req.schema_name, q: req.query, n: calls, items: Array.from({ length: size }, (_, i) => ({ i, text: 'cow record '.repeat(5) })) });
  };
  app.get('/short', cache.cacheRoute({ group: 't', ttl: 1 }), handler);
  app.get('/long', cache.cacheRoute({ group: 't', ttl: 60 }), handler);
  app.get('/slow', cache.cacheRoute({ group: 't', ttl: 60 }), (req, res) => setTimeout(() => handler(req, res), 150));
  app.get('/rec/:id', cache.cacheRoute({ group: 't', ttl: 60, notFoundTtl: 30 }), handler);
  app.get('/only', cache.cacheRoute({ group: 't', ttl: 60, when: r => r.query.limit === '1' }), handler);
  await new Promise(r => { server = app.listen(0, '127.0.0.1', r); });
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(async () => { if (server) server.close(); await cache.close(); });

const t = (name, fn) => test(name, { skip: !ENABLED && 'REDIS_ENABLED is not true in .env.test' }, fn);

t('miss then hit: identical bytes, handler runs once', async () => {
  const before = calls;
  const a = await get('/long?x=1', farmA), b = await get('/long?x=1', farmA);
  assert.strictEqual(a.cache, 'MISS'); assert.strictEqual(b.cache, 'HIT');
  assert.strictEqual(a.body, b.body);
  assert.strictEqual(calls - before, 1);
});

t('query normalization: parameter order and empty values do not create new keys', async () => {
  await get('/long?b=2&a=1', farmA);
  assert.strictEqual((await get('/long?a=1&b=2&c=', farmA)).cache, 'HIT');
  assert.strictEqual((await get('/long?a=1&b=3', farmA)).cache, 'MISS');
});

t('farm isolation: another farm never receives the first farm\'s entry', async () => {
  const a = await get('/long?iso=1', farmA);
  const b = await get('/long?iso=1', farmB);
  assert.strictEqual(b.cache, 'MISS');
  assert.strictEqual(JSON.parse(a.body).farm, farmA);
  assert.strictEqual(JSON.parse(b.body).farm, farmB);
});

t('bump(farm) invalidates that farm only (no SCAN / FLUSH)', async () => {
  await get('/long?inv=1', farmA); await get('/long?inv=1', farmB);
  await cache.bump(farmA);
  assert.strictEqual((await get('/long?inv=1', farmA)).cache, 'MISS');
  assert.strictEqual((await get('/long?inv=1', farmB)).cache, 'HIT');
});

t('TTL expiry (1 s, ±10 % jitter)', async () => {
  await get('/short?e=1', farmA);
  assert.strictEqual((await get('/short?e=1', farmA)).cache, 'HIT');
  await new Promise(r => setTimeout(r, 1700));
  assert.strictEqual((await get('/short?e=1', farmA)).cache, 'MISS');
  for (let i = 0; i < 200; i++) { const j = cache.jitter(300); assert.ok(j >= 270 && j <= 330); }
});

t('large payload is gzip-compressed in Redis and returned byte-identical', async () => {
  size = 2000; // ~200 kB JSON
  const comp0 = cache._metrics.compressed;
  const a = await get('/long?big=1', farmA);
  await new Promise(r => setTimeout(r, 100));
  const b = await get('/long?big=1', farmA);
  size = 10;
  assert.strictEqual(b.cache, 'HIT');
  assert.strictEqual(a.body, b.body);
  assert.ok(a.body.length > 150000);
  assert.ok(cache._metrics.compressed > comp0);
});

t('404 of a single-record lookup is cached briefly (penetration protection); 500 is never cached', async () => {
  status = 404;
  const a = await get('/rec/missing', farmA), b = await get('/rec/missing', farmA);
  assert.strictEqual(a.status, 404); assert.strictEqual(b.status, 404); assert.strictEqual(b.cache, 'HIT');
  status = 500;
  await get('/long?err=1', farmA);
  assert.strictEqual((await get('/long?err=1', farmA)).cache, 'MISS');
  status = 200;
});

t('`when` limits caching (e.g. counts only, never full lists)', async () => {
  assert.strictEqual((await get('/only?limit=50', farmA)).cache, 'BYPASS');
  await get('/only?limit=1', farmA);
  assert.strictEqual((await get('/only?limit=1', farmA)).cache, 'HIT');
});

t('stampede: 20 concurrent misses for one key run the handler once', async () => {
  const before = calls;
  const r = await Promise.all(Array.from({ length: 20 }, () => get('/slow?s=1', farmA)));
  assert.strictEqual(calls - before, 1);
  assert.ok(r.every(x => x.status === 200 && x.body === r[0].body));
  assert.strictEqual(r.filter(x => x.cache === 'COALESCED').length, 19);
});

t('tenantDb: only a COMMITTED write invalidates (not reads, not rollbacks)', async () => {
  const bumped = [];
  const fakeClient = { query: async () => ({ rows: [] }), release() {} };
  const get = createGetClientDb({ connect: async () => fakeClient }, { onCommitWrite: s => bumped.push(s) });
  let db = await get(farmA); await db.query('SELECT 1'); await db.release();
  assert.deepStrictEqual(bumped, [], 'read-only transaction');
  db = await get(farmA); await db.query('INSERT INTO cows (x) VALUES (1)'); await db.query('ROLLBACK'); await db.release();
  assert.deepStrictEqual(bumped, [], 'rolled back');
  db = await get(farmA); await db.query('UPDATE cows SET a = 1'); await db.release();
  assert.deepStrictEqual(bumped, [farmA], 'committed on release');
  db = await get(farmB); await db.query('BEGIN'); await db.query('DELETE FROM cows WHERE id = $1', ['x']); await db.query('COMMIT');
  assert.deepStrictEqual(bumped, [farmA, farmB], "handler's own COMMIT");
  await db.release();
  assert.deepStrictEqual(bumped, [farmA, farmB], 'not twice');
  const failing = { query: async (q) => { if (q === 'COMMIT') throw new Error('commit failed'); return { rows: [] }; }, release() {} };
  const get2 = createGetClientDb({ connect: async () => failing }, { onCommitWrite: s => bumped.push(s) });
  db = await get2(farmA); await db.query('INSERT INTO x VALUES (1)'); await db.release();
  assert.deepStrictEqual(bumped, [farmA, farmB], 'failed commit does not invalidate');
});

t('tenantDb: invalidation is awaited BEFORE the first write runs (responses sent before release stay fresh)', async () => {
  const order = [];
  const client = { query: async (q) => { order.push(typeof q === 'string' ? q.split(';')[0] : 'q'); return { rows: [] }; }, release() {} };
  const get = createGetClientDb({ connect: async () => client }, {
    onWriteStart: async s => { await new Promise(r => setTimeout(r, 20)); order.push('bump-start:' + s); },
    onCommitWrite: s => order.push('bump-commit:' + s),
  });
  const db = await get(farmA);
  await db.query('SELECT 1');
  await db.query('INSERT INTO cows (x) VALUES (1)');
  await db.query('UPDATE cows SET x = 2'); // same transaction: no second pre-bump
  await db.release();
  assert.deepStrictEqual(order, ['BEGIN', 'SELECT 1', `bump-start:${farmA}`, 'INSERT INTO cows (x) VALUES (1)', 'UPDATE cows SET x = 2', 'COMMIT', `bump-commit:${farmA}`]);
  const ro = await get(farmB); await ro.query('SELECT 2'); await ro.release();
  assert.ok(!order.some(x => x.endsWith(farmB)), 'reads never invalidate');
  const failing = createGetClientDb({ connect: async () => client }, { onWriteStart: async () => { throw new Error('redis down'); } });
  const f = await failing(farmA);
  await f.query('INSERT INTO cows (x) VALUES (3)'); // a failing invalidation never fails the write
  await f.release();
});

t('Redis unreachable: requests bypass to the handler, no errors (separate process)', async () => {
  const script = `
    const cache = require(${JSON.stringify(path.join(__dirname, '..', 'utils', 'cache'))});
    const express = require(${JSON.stringify(require.resolve('express'))});
    (async () => {
      await cache.init({ host: '127.0.0.1', port: 6399, db: 0, defaultTtl: 60, maxConnections: 2 });
      const app = express(); let calls = 0;
      app.use((req, _r, n) => { req.schema_name = 'farm_x'; n(); });
      app.get('/x', cache.cacheRoute({ group: 'g', ttl: 60 }), (req, res) => { calls++; res.json({ ok: true }); });
      const s = app.listen(0, async () => {
        const u = 'http://127.0.0.1:' + s.address().port + '/x';
        const out = []; for (let i = 0; i < 3; i++) { const t0 = Date.now(); const r = await fetch(u); out.push([r.status, r.headers.get('x-cache'), Date.now() - t0]); }
        console.log(JSON.stringify({ out, calls })); s.close(); await cache.close(); process.exit(0);
      });
    })();`;
  const res = JSON.parse(execFileSync(process.execPath, ['-e', script], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim().split('\n').pop());
  assert.strictEqual(res.calls, 3);
  assert.ok(res.out.every(([st, xc, ms]) => st === 200 && xc === 'BYPASS' && ms < 500), JSON.stringify(res.out));
});
