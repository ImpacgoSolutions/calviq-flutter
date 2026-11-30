// Unit tests for utils/tenantDb.js (connection lifetime, PERFORMANCE_AUDIT.md P0-1)
// and utils/querybatch.js — no database needed (fake pool / client).
const test = require('node:test');
const assert = require('node:assert');
const { createGetClientDb } = require('../utils/tenantDb');
const { inline, literal } = require('../utils/querybatch');

const sleep = ms => new Promise(r => setTimeout(r, ms));

function fakePool() {
  const log = [];
  const client = {
    released: null,
    query: async (sql, params) => {
      log.push(typeof sql === 'string' ? sql.split(';')[0].trim() : sql);
      if (/pg_sleep_fake\((\d+)\)/.test(sql)) await sleep(Number(RegExp.$1));
      return { rows: [], rowCount: 0 };
    },
    release: (err) => { client.released = err ? 'destroyed' : 'returned'; },
  };
  return { pool: { connect: async () => client }, client, log };
}

test('one round trip opens the transaction with schema and timeouts', async () => {
  const { pool, log } = fakePool();
  const get = createGetClientDb(pool, { statementTimeoutMs: 30000, txMaxMs: 120000 });
  const db = await get('farm_x');
  assert.strictEqual(log.length, 1, 'BEGIN + SET LOCALs must be a single query');
  await db.release();
  assert.deepStrictEqual(log, ['BEGIN', 'COMMIT']);
});

test('invalid schema names are rejected before any connection is used', async () => {
  const { pool, log } = fakePool();
  const get = createGetClientDb(pool);
  await assert.rejects(get('farm_x"; DROP TABLE cows; --'), /invalid schema/);
  await assert.rejects(get(''), /schema_name missing/);
  assert.strictEqual(log.length, 0);
});

test('a BUSY request is not committed or released by the idle safety net (was the 8 s bug)', async () => {
  const { pool, client, log } = fakePool();
  const get = createGetClientDb(pool, { idleReleaseMs: 40, txMaxMs: 5000 });
  const db = await get('farm_x');
  // like the old group vaccination: many statements, total time far beyond the idle limit
  for (let i = 0; i < 12; i++) await db.query('INSERT pg_sleep_fake(15)');
  assert.strictEqual(client.released, null, 'still held by the request');
  assert.ok(!log.includes('COMMIT'), 'nothing committed half-way');
  await db.release();
  assert.strictEqual(client.released, 'returned');
  assert.strictEqual(log.filter(x => x === 'COMMIT').length, 1);
});

test('a long single statement is not interrupted by the idle safety net', async () => {
  const { pool, client } = fakePool();
  const get = createGetClientDb(pool, { idleReleaseMs: 30, txMaxMs: 5000 });
  const db = await get('farm_x');
  await db.query('SELECT pg_sleep_fake(150)');
  assert.strictEqual(client.released, null);
  await db.release();
  assert.strictEqual(client.released, 'returned');
});

test('a forgotten release() is still committed and returned once idle', async () => {
  const { pool, client, log } = fakePool();
  const get = createGetClientDb(pool, { idleReleaseMs: 30, txMaxMs: 5000 });
  const db = await get('farm_x');
  await db.query('SELECT 1');
  await sleep(120);
  assert.strictEqual(client.released, 'returned');
  assert.ok(log.includes('COMMIT'));
});

test('hard cap rolls back by destroying the connection (never commits), later queries fail', async () => {
  const { pool, client, log } = fakePool();
  const get = createGetClientDb(pool, { idleReleaseMs: 20, txMaxMs: 80 });
  const db = await get('farm_x');
  const slow = db.query('SELECT pg_sleep_fake(300)');
  await sleep(160);
  assert.strictEqual(client.released, 'destroyed');
  assert.ok(!log.includes('COMMIT'));
  await slow.catch(() => {});
  await assert.rejects(db.query('INSERT x'), /already released/);
});

test('queries after release() are rejected (never reach a pooled connection)', async () => {
  const { pool, log } = fakePool();
  const get = createGetClientDb(pool);
  const db = await get('farm_x');
  await db.release();
  await db.release(); // idempotent
  await assert.rejects(db.query('SELECT 1'), /already released/);
  assert.deepStrictEqual(log, ['BEGIN', 'COMMIT']);
});

test('release on response finish (res hook)', async () => {
  const { pool, client } = fakePool();
  const get = createGetClientDb(pool);
  const handlers = {};
  const res = { writableFinished: false, once: (ev, fn) => { handlers[ev] = fn; } };
  await get('farm_x', res);
  await handlers.finish();
  assert.strictEqual(client.released, 'returned');
});

test('queryBatch inlines only server-trusted values', () => {
  const id = '11111111-2222-3333-4444-555555555555';
  assert.strictEqual(inline('SELECT 1 WHERE a = $1 AND b = $2 AND c = $10', [id, 7, 0, 0, 0, 0, 0, 0, 0, true]),
    `SELECT 1 WHERE a = '${id}' AND b = 7 AND c = TRUE`);
  assert.strictEqual(literal('2026-11-27'), "'2026-11-27'");
  assert.strictEqual(literal(null), 'NULL');
  assert.throws(() => literal("x' OR '1'='1"), /only uuid/);
  assert.throws(() => literal('Robert'), /only uuid/);
  assert.throws(() => literal(NaN), /non-finite/);
  assert.throws(() => inline('SELECT $2', [1]), /missing parameter/);
  assert.throws(() => inline('SELECT $$x$$', []), /dollar-quoted/);
});
