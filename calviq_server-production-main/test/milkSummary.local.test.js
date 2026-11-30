// milk_daily_summary + milk_month_summary trigger correctness — LOCAL database only.
//   node --test test/milkSummary.local.test.js       (needs .env.bench and the farm
//   cacheapi_a, created by `npm run test:cache:local`; skipped otherwise)
// Every step is followed by milkSummary.verify(): summary rows must equal a fresh
// aggregate of milk_production_entries. All rows written are removed at the end.
const test = require('node:test');
const assert = require('node:assert');
const path = require('path');
const fs = require('fs');
const { Pool } = require('pg');
const milkSummary = require('../utils/milkSummary');

const envFile = path.join(__dirname, '..', '.env.bench');
const env = fs.existsSync(envFile) ? require('dotenv').parse(fs.readFileSync(envFile)) : {};
const local = ['127.0.0.1', 'localhost', '::1'].includes(env.DB_HOST) && /bench|test/i.test(env.DB_NAME || '');
const pool = local ? new Pool({ host: env.DB_HOST, port: +env.DB_PORT, database: env.DB_NAME, user: env.DB_USER, password: env.DB_PASSWORD, ssl: false, max: 12 }) : null;
const MARK = 777.78; // midday_milk marker of every test row (cleanup); numeric(10,2), so it must have 2 decimals
let farm = null;

async function setup() {
  if (!pool) return null;
  const a = (await pool.query(`SELECT id, schema_name FROM public.admins WHERE username = 'cacheapi_a'`)).rows[0];
  if (!a) return null;
  const S = `"${a.schema_name}"`;
  const c = await pool.connect();
  try { await milkSummary.ensure(c, a.schema_name); } finally { c.release(); } // builds month table if missing
  const cows = (await pool.query(`SELECT id FROM ${S}.cows ORDER BY tag_number LIMIT 6`)).rows.map(r => r.id);
  return { admin: a.id, schema: a.schema_name, S, cows };
}
const skip = () => (!farm || farm.cows.length < 6) && 'needs .env.bench and farm cacheapi_a (run npm run test:cache:local once)';
const t = (name, fn) => test(name, async (ctx) => { const why = skip(); if (why) return ctx.skip(why); await fn(); });

async function verify() {
  const c = await pool.connect();
  try { return await milkSummary.verify(c, farm.schema); } finally { c.release(); }
}
async function assertExact(label) {
  const v = await verify();
  assert.ok(v.ok, `${label}: ${JSON.stringify(v)}`);
}
const ins = (cl, cow, date) => cl.query(
  `INSERT INTO ${farm.S}.milk_production_entries (cow_id, entry_date, morning_milk, midday_milk, admin_id) VALUES ($1, $2, 5, ${MARK}, $3) RETURNING id`,
  [cow, date, farm.admin]).then(r => r.rows[0].id);
const monthCount = async (month) => (await pool.query(
  `SELECT cow_count FROM ${farm.S}.milk_month_summary WHERE admin_id = $1 AND month = $2`, [farm.admin, month])).rows[0]?.cow_count ?? 0;

test.before(async () => { farm = await setup(); });
test.after(async () => {
  if (farm) {
    await pool.query(`DELETE FROM ${farm.S}.milk_production_entries WHERE midday_milk = ${MARK}`);
    const v = await verify();
    assert.ok(v.ok, 'after cleanup: ' + JSON.stringify(v));
  }
  if (pool) await pool.end();
});

t('insert / duplicate / update / move / delete keep month and day counts exact', async () => {
  const [c1, c2, c3] = farm.cows;
  const base = await monthCount('2031-03-01');
  const e1 = await ins(pool, c1, '2031-03-05');
  const e2 = await ins(pool, c1, '2031-03-20'); // same cow, same month: month count unchanged
  const e3 = await ins(pool, c2, '2031-03-20');
  assert.strictEqual(await monthCount('2031-03-01'), base + 2);
  await assertExact('after inserts');
  await pool.query(`UPDATE ${farm.S}.milk_production_entries SET morning_milk = 9 WHERE id = $1`, [e1]); // value-only update
  assert.strictEqual(await monthCount('2031-03-01'), base + 2);
  await pool.query(`UPDATE ${farm.S}.milk_production_entries SET entry_date = '2031-04-02' WHERE id = $1`, [e3]); // move to next month
  assert.strictEqual(await monthCount('2031-03-01'), base + 1);
  assert.strictEqual(await monthCount('2031-04-01'), 1);
  await pool.query(`UPDATE ${farm.S}.milk_production_entries SET cow_id = $2 WHERE id = $1`, [e2, c3]); // change cow
  assert.strictEqual(await monthCount('2031-03-01'), base + 2); // c1 (e1) and c3 (e2)
  await assertExact('after updates');
  await pool.query(`DELETE FROM ${farm.S}.milk_production_entries WHERE id = ANY($1)`, [[e1, e2]]);
  assert.strictEqual(await monthCount('2031-03-01'), base);
  await pool.query(`INSERT INTO ${farm.S}.milk_production_entries (cow_id, entry_date, morning_milk, midday_milk, admin_id) VALUES (NULL, '2031-03-07', 3, ${MARK}, $1)`, [farm.admin]);
  assert.strictEqual(await monthCount('2031-03-01'), base, 'an entry without a cow is not a cow');
  await assertExact('after deletes and a cow-less entry');
});

t('concurrent writers of the same cow and month: count stays exact (no lost or double count)', async () => {
  const cow = farm.cows[3];
  const before = await monthCount('2031-05-01');
  // 10 transactions insert the same cow in the same month at once, each on another day
  await Promise.all(Array.from({ length: 10 }, async (_, i) => {
    const c = await pool.connect();
    try { await c.query('BEGIN'); await ins(c, cow, `2031-05-${String(i + 1).padStart(2, '0')}`); await new Promise(r => setTimeout(r, 20)); await c.query('COMMIT'); }
    finally { c.release(); }
  }));
  assert.strictEqual(await monthCount('2031-05-01'), before + 1);
  // and remove them concurrently again
  const ids = (await pool.query(`SELECT id FROM ${farm.S}.milk_production_entries WHERE cow_id = $1 AND entry_date >= '2031-05-01' AND entry_date < '2031-06-01' AND midday_milk = ${MARK}`, [cow])).rows.map(r => r.id);
  await Promise.all(ids.map(async id => {
    const c = await pool.connect();
    try { await c.query('BEGIN'); await c.query(`DELETE FROM ${farm.S}.milk_production_entries WHERE id = $1`, [id]); await new Promise(r => setTimeout(r, 20)); await c.query('COMMIT'); }
    finally { c.release(); }
  }));
  assert.strictEqual(await monthCount('2031-05-01'), before);
  await assertExact('after concurrent writers');
});

t('multi-day bulk write + single write in the same month: no deadlock', async () => {
  const [a, b] = [farm.cows[4], farm.cows[5]];
  const bulk = (async () => {
    const c = await pool.connect();
    try {
      await c.query('BEGIN');
      await ins(c, a, '2031-06-03');
      await new Promise(r => setTimeout(r, 150)); // let the single writer start in between
      await ins(c, a, '2031-06-10');                // a second day of the same month
      await c.query('COMMIT');
    } finally { c.release(); }
  })();
  await new Promise(r => setTimeout(r, 50));
  const single = (async () => {
    const c = await pool.connect();
    try { await c.query('BEGIN'); await ins(c, b, '2031-06-10'); await c.query('COMMIT'); } finally { c.release(); }
  })();
  await Promise.all([bulk, single]); // a deadlock would reject one of them
  assert.strictEqual(await monthCount('2031-06-01'), 2);
  await assertExact('after bulk + single');
});

t('ONE statement writing several entries of the same cow (multi-row insert, update, delete)', async () => {
  const cow = farm.cows[0];
  const dayCount = async (d) => (await pool.query(`SELECT cow_count FROM ${farm.S}.milk_daily_summary WHERE admin_id = $1 AND entry_date = $2`, [farm.admin, d])).rows[0]?.cow_count ?? 0;
  // 5 entries of one cow in one INSERT: 3 on the same day, 2 on other days of the month
  await pool.query(`INSERT INTO ${farm.S}.milk_production_entries (cow_id, entry_date, morning_milk, midday_milk, admin_id)
                    SELECT $1, d::date, 4, ${MARK}, $2 FROM unnest(ARRAY['2031-07-01','2031-07-01','2031-07-01','2031-07-02','2031-07-09']) d`, [cow, farm.admin]);
  assert.strictEqual(await monthCount('2031-07-01'), 1);
  assert.strictEqual(await dayCount('2031-07-01'), 1);
  await assertExact('multi-row insert');
  // one UPDATE moving all of them to another month
  await pool.query(`UPDATE ${farm.S}.milk_production_entries SET entry_date = entry_date + 31 WHERE cow_id = $1 AND midday_milk = ${MARK} AND entry_date >= '2031-07-01' AND entry_date < '2031-08-01'`, [cow]);
  assert.strictEqual(await monthCount('2031-07-01'), 0);
  assert.strictEqual(await monthCount('2031-08-01'), 1);
  await assertExact('multi-row move');
  // one DELETE of all of them (what deleting a cow does through ON DELETE CASCADE)
  await pool.query(`DELETE FROM ${farm.S}.milk_production_entries WHERE cow_id = $1 AND midday_milk = ${MARK} AND entry_date >= '2031-08-01' AND entry_date < '2031-09-01'`, [cow]);
  assert.strictEqual(await monthCount('2031-08-01'), 0);
  await assertExact('multi-row delete');
});

t('deleting a cow (ON DELETE CASCADE removes its entries) keeps counts exact', async () => {
  const c = await pool.connect();
  try {
    await c.query('BEGIN'); // rolled back at the end: the farm keeps its cows
    const cow = (await c.query(`INSERT INTO ${farm.S}.cows (tag_number, status, is_active, admin_id) VALUES ('CT-TMP', 'Lactating', true, $1) RETURNING id`, [farm.admin])).rows[0].id;
    for (const d of ['2031-09-01', '2031-09-02', '2031-09-02', '2031-09-15']) await ins(c, cow, d);
    const mc = async () => (await c.query(`SELECT cow_count FROM ${farm.S}.milk_month_summary WHERE admin_id = $1 AND month = '2031-09-01'`, [farm.admin])).rows[0]?.cow_count ?? 0;
    const before = await mc();
    await c.query(`DELETE FROM ${farm.S}.cows WHERE id = $1`, [cow]);
    assert.strictEqual(await mc(), before - 1, 'the cow is removed once, not once per entry');
    const v = await milkSummary.verify(c, farm.schema);
    assert.ok(v.ok, 'after cascade: ' + JSON.stringify(v));
  } finally { await c.query('ROLLBACK'); c.release(); }
});
