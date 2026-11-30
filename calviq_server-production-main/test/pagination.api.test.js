// REST API integration tests for the standard pagination — run against a
// server connected to calviq_test (never production):
//
//   CALVIQ_API=http://localhost:3000/api \
//   CALVIQ_USER=<farm A username> CALVIQ_PASS=<password> \
//   [CALVIQ_USER2=<farm B username> CALVIQ_PASS2=<password>] \
//   [CALVIQ_SA_EMAIL=<super admin email> CALVIQ_SA_PASS=<password>] \
//   npm run test:api
//
// Credentials come from the environment only (nothing is stored here).
// Tests that need farm B or the super admin are skipped when not configured.
const test = require('node:test');
const assert = require('node:assert/strict');

const API = process.env.CALVIQ_API || 'http://localhost:3000/api';
const env = k => process.env[k] && process.env[k].trim();

async function call(path, token, opts = {}) {
  const r = await fetch(API + path, { ...opts, headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}), ...(opts.headers || {}) } });
  let body = null; try { body = await r.json(); } catch (_) {}
  return { status: r.status, body, headers: r.headers };
}
const login = async (u, p) => (await call('/login', null, { method: 'POST', body: JSON.stringify({ username: u, password: p }) })).body?.token;
const saLogin = async (e, p) => (await call('/super-admin/login', null, { method: 'POST', body: JSON.stringify({ email: e, password: p }) })).body?.token;

// Paginated farm list endpoints (all use the shared utility)
const FARM_LISTS = ['/cows', '/calves', '/treatments', '/vaccinations', '/milk/all', '/feed', '/issues', '/healthissue',
  '/vet-visits', '/tasks', '/finance/transactions', '/calving-records', '/insemination', '/heat-detection', '/pregnancy-scans',
  '/cow-scc', '/mastitis', '/inventory', '/equipment', '/bcs-records', '/supplement-logs', '/bulk-tank', '/herd/dry-cows',
  '/blocks', '/staff', '/semen', '/bulls', '/maintenance', '/water-readings', '/compliance/movements'];

let tokenA, tokenB, saToken;
test.before(async () => {
  assert.ok(env('CALVIQ_USER') && env('CALVIQ_PASS'), 'set CALVIQ_USER / CALVIQ_PASS (a calviq_test farm login)');
  tokenA = await login(env('CALVIQ_USER'), env('CALVIQ_PASS'));
  assert.ok(tokenA, 'farm A login failed');
  if (env('CALVIQ_USER2')) tokenB = await login(env('CALVIQ_USER2'), env('CALVIQ_PASS2'));
  if (env('CALVIQ_SA_EMAIL')) saToken = await saLogin(env('CALVIQ_SA_EMAIL'), env('CALVIQ_SA_PASS'));
});

// Walks every page by cursor; returns the ids in order.
async function walk(path, token, limit, maxPages = Infinity) {
  const sep = path.includes('?') ? '&' : '?';
  const ids = []; let cursor = null; let pages = 0;
  do {
    const r = await call(`${path}${sep}limit=${limit}${cursor ? `&cursor=${encodeURIComponent(cursor)}` : ''}`, token);
    assert.equal(r.status, 200, `${path} page ${pages + 1}: ${JSON.stringify(r.body)}`);
    assert.ok(r.body.data.length <= limit, `${path}: more rows than limit`);
    ids.push(...r.body.data.map(x => String(x.id)));
    cursor = r.body.pagination.next_cursor;
    assert.equal(r.body.pagination.has_more, cursor !== null, `${path}: has_more and next_cursor disagree`);
    if (++pages > 2000) throw new Error('runaway walk');
  } while (cursor && pages < maxPages);
  return ids;
}

test('standard response envelope on every paginated list', async () => {
  for (const p of FARM_LISTS) {
    const r = await call(`${p}?limit=5`, tokenA);
    assert.equal(r.status, 200, `${p}: ${JSON.stringify(r.body)}`);
    assert.equal(r.body.success, true, p);
    assert.ok(Array.isArray(r.body.data), `${p}: data is not an array`);
    assert.ok(r.body.data.length <= 5, p);
    const pg = r.body.pagination;
    assert.equal(pg.limit, 5, p);
    assert.equal(typeof pg.has_more, 'boolean', p);
    assert.ok(pg.next_cursor === null || typeof pg.next_cursor === 'string', p);
    assert.equal(pg.has_more, pg.next_cursor !== null, p);
  }
});

test('COUNT only when asked: total_records null by default, exact with include_total=true', async () => {
  for (const p of ['/cows', '/treatments', '/milk/all', '/tasks', '/calving-records']) {
    const plain = await call(`${p}?limit=3`, tokenA);
    assert.equal(plain.body.pagination.total_records, null, `${p}: counted without being asked`);
    const counted = await call(`${p}?limit=3&include_total=true`, tokenA);
    assert.equal(typeof counted.body.pagination.total_records, 'number', p);
    // walking every page returns exactly total_records unique records
    const ids = await walk(p, tokenA, 7);
    assert.equal(new Set(ids).size, ids.length, `${p}: duplicate records across pages`);
    assert.equal(ids.length, counted.body.pagination.total_records, `${p}: walk ≠ total`);
  }
});

test('limit bounds: max 200 enforced, 0 / negative / text rejected', async () => {
  const big = await call('/cows?limit=5000', tokenA);
  assert.equal(big.status, 200);
  assert.equal(big.body.pagination.limit, 200);
  assert.ok(big.body.data.length <= 200);
  for (const bad of ['0', '-5', 'ten', '1.5']) {
    const r = await call(`/treatments?limit=${bad}`, tokenA);
    assert.equal(r.status, 400, `limit=${bad}`);
    assert.equal(r.body.code, 'INVALID_PAGINATION');
  }
});

test('cursor validation: tampered, garbage, replayed with other filters / endpoint → 400 CURSOR_INVALID', async () => {
  const first = await call('/treatments?limit=1', tokenA);
  const cur = first.body.pagination.next_cursor;
  if (!cur) return test.skip?.('farm A has fewer than 2 treatments');
  const [payload, sig] = cur.split('.');
  const tampered = Buffer.from(JSON.stringify({ v: 1, s: 'treatment_date', d: 'DESC', k: ['2099-01-01', '00000000-0000-0000-0000-000000000000'] })).toString('base64url') + '.' + sig;
  for (const [label, path] of [
    ['tampered', `/treatments?limit=1&cursor=${encodeURIComponent(tampered)}`],
    ['garbage', '/treatments?limit=1&cursor=abc'],
    ['unsigned', `/treatments?limit=1&cursor=${payload}`],
    ['other filter', `/treatments?limit=1&search=x&cursor=${encodeURIComponent(cur)}`],
    ['other sort', `/treatments?limit=1&sort_by=created_at&cursor=${encodeURIComponent(cur)}`],
    ['other endpoint', `/vaccinations?limit=1&cursor=${encodeURIComponent(cur)}`],
  ]) {
    const r = await call(path, tokenA);
    assert.equal(r.status, 400, label);
    assert.equal(r.body.code, 'CURSOR_INVALID', label);
  }
  const ok = await call(`/treatments?limit=1&cursor=${encodeURIComponent(cur)}`, tokenA);
  assert.equal(ok.status, 200, 'genuine cursor rejected');
  // include_total is a control param: it does not invalidate the cursor
  const ok2 = await call(`/treatments?limit=1&include_total=true&cursor=${encodeURIComponent(cur)}`, tokenA);
  assert.equal(ok2.status, 200);
  assert.equal(ok2.body.pagination.total_records, null, 'cursor pages never count');
});

test('filter validation → 400 INVALID_FILTER (no 500s)', async () => {
  const cases = [
    '/cows?limit=5&block_id=not-a-uuid',
    "/treatments?limit=5&cow_id=1' OR '1'='1",
    '/treatments?limit=5&requires_followup=maybe',
    '/vaccinations?limit=5&cow_id=123',
    '/feed?limit=5&cow_id=xyz',
    '/milk/all?limit=5&cow_id=1;DROP TABLE cows',
    '/staff?limit=5&is_active=perhaps',
    '/herd/dry-cows?limit=5&calving_window=never',
    '/calving-records?limit=5&calf_alive=sometimes',
    '/blocks/not-a-uuid/animals?limit=5',
    '/weight/cow/not-a-uuid?limit=5',
    '/movements/cow/123?limit=5',
    `/cows?limit=5&search=${'x'.repeat(101)}`,
    `/cows?limit=5&status=${'y'.repeat(101)}`,
    '/healthissue?limit=5&status=unknown',
  ];
  // routes that already validated the id before pagination keep their own 400 body
  const ownCheck = new Set(['/blocks/not-a-uuid/animals?limit=5']);
  for (const p of cases) {
    const r = await call(p.replace(/ /g, '%20').replace(/'/g, '%27').replace(/;/g, '%3B'), tokenA);
    assert.equal(r.status, 400, `${p} → ${r.status} ${JSON.stringify(r.body)}`);
    if (!ownCheck.has(p)) assert.equal(r.body.code, 'INVALID_FILTER', p);
  }
  for (const p of ['/treatments?limit=5&start_date=2026-02-30', '/treatments?limit=5&start_date=yesterday',
    '/treatments?limit=5&sort_by=password_hash', '/treatments?limit=5&sort_order=sideways']) {
    const r = await call(p, tokenA);
    assert.equal(r.status, 400, p);
  }
});

test('SQL injection in search / filters is treated as plain text', async () => {
  const all = await call('/cows?limit=200&include_total=true', tokenA);
  for (const s of ["' OR 1=1 --", "%' OR '%'='", "x'); DROP TABLE cows; --", '\\', '%', '_']) {
    const r = await call(`/cows?limit=200&include_total=true&search=${encodeURIComponent(s)}`, tokenA);
    assert.equal(r.status, 200, s);
    assert.ok(r.body.pagination.total_records <= all.body.pagination.total_records, s);
    if (s !== '%' && s !== '_' && s !== '\\') assert.equal(r.body.pagination.total_records, 0, `${s} matched rows`);
  }
  // '%' and '_' are literal characters, not wildcards
  const pct = await call('/cows?limit=5&include_total=true&search=%25', tokenA);
  assert.ok(pct.body.pagination.total_records < Math.max(1, all.body.pagination.total_records) || all.body.pagination.total_records === 0);
  const still = await call('/cows?limit=1&include_total=true', tokenA);
  assert.equal(still.body.pagination.total_records, all.body.pagination.total_records, 'data changed');
});

// The server's LEGACY_LISTS mode (utils/legacyLists.js) decides what an unpaged
// call to a retired list returns; read it from the same env file the server uses.
const LEGACY_PAGED = (() => {
  try {
    const e = require('dotenv').parse(require('fs').readFileSync(require('path').join(__dirname, '..', '.env.test')));
    return String(e.LEGACY_LISTS || 'full').toLowerCase() === 'paged';
  } catch { return false; }
})();

test('legacy calls (no paging params) keep their old shape', { skip: LEGACY_PAGED && 'LEGACY_LISTS=paged: covered by the retired-lists test' }, async () => {
  const cows = await call('/cows', tokenA);
  assert.equal(cows.status, 200);
  assert.equal(cows.body.pagination, undefined, '/cows legacy gained pagination');
  assert.ok(Array.isArray(cows.body.data));
  // legacy calls are not validated (unchanged behaviour)
  const legacy = await call('/treatments?requires_followup=maybe', tokenA);
  assert.notEqual(legacy.status, 400);
  // /healthissue always paginated: legacy call still gets its total
  const hi = await call('/healthissue', tokenA);
  assert.equal(typeof hi.body.pagination.total_records, 'number');
});

test('LEGACY_LISTS=paged: unpaged calls to retired lists get page 1; explicit paging and tag lookups unchanged',
  { skip: !LEGACY_PAGED && 'LEGACY_LISTS=full (default): legacy shape covered above' }, async () => {
  for (const p of ['/cows', '/treatments', '/milk/all', '/vaccinations', '/tasks']) {
    const r = await call(p, tokenA);
    assert.equal(r.status, 200, p);
    assert.ok(Array.isArray(r.body.data) && r.body.data.length <= 50, `${p}: at most one page`);
    assert.equal(typeof r.body.pagination, 'object', `${p}: paged envelope`);
  }
  const explicit = await call('/treatments?limit=3', tokenA);
  assert.ok(explicit.body.data.length <= 3);
  const one = (await call('/cows?limit=1', tokenA)).body.data[0];
  if (one) {
    const byTag = await call(`/cows?tag=${encodeURIComponent(one.tag_number)}`, tokenA);
    assert.equal(byTag.body.pagination, undefined, 'tag lookup keeps the legacy shape');
    assert.ok(byTag.body.data.some(c => c.id === one.id));
  }
  const notRetired = await call('/inventory', tokenA);
  assert.ok(Array.isArray(notRetired.body), 'endpoints the app still reads in full are untouched');
});

test('authentication required; farm token cannot use super admin lists', async () => {
  for (const p of ['/cows?limit=5', '/treatments?limit=5', '/milk/all?limit=5']) {
    const r = await call(p, null);
    assert.ok([401, 403].includes(r.status), `${p} without token → ${r.status}`);
    const bad = await call(p, 'not.a.token');
    assert.ok([401, 403].includes(bad.status), `${p} with bad token → ${bad.status}`);
  }
  for (const p of ['/super-admin/audit-logs?limit=5', '/admins?limit=5', '/super-admin/notifications?limit=5']) {
    const r = await call(p, tokenA);
    assert.ok([401, 403].includes(r.status), `${p} with farm token → ${r.status}`);
  }
});

test('tenant isolation on every page (needs CALVIQ_USER2)', async (t) => {
  if (!tokenB) return t.skip('CALVIQ_USER2 not set');
  for (const p of ['/cows', '/treatments', '/milk/all', '/finance/transactions', '/tasks', '/calving-records']) {
    const a = new Set(await walk(p, tokenA, 50));
    const b = await walk(p, tokenB, 200, 10);   // farm B may be large: first 2,000 rows
    assert.equal(b.filter(id => a.has(id)).length, 0, `${p}: farm B sees farm A records`);
  }
  // a cursor issued to farm A is useless to farm B
  const first = await call('/milk/all?limit=1', tokenA);
  if (first.body.pagination.next_cursor) {
    const r = await call(`/milk/all?limit=1&cursor=${encodeURIComponent(first.body.pagination.next_cursor)}`, tokenB);
    assert.equal(r.status, 400);
    assert.equal(r.body.code, 'CURSOR_INVALID');
  }
});

test('super admin audit log: standard envelope with limit/cursor, array for page= (needs CALVIQ_SA_EMAIL)', async (t) => {
  if (!saToken) return t.skip('CALVIQ_SA_EMAIL not set');
  const r = await call('/super-admin/audit-logs?limit=2', saToken);
  assert.equal(r.status, 200);
  assert.equal(r.body.success, true);
  assert.ok(Array.isArray(r.body.data));
  assert.equal(r.body.pagination.limit, 2);
  if (r.body.pagination.next_cursor) {
    const n = await call(`/super-admin/audit-logs?limit=2&cursor=${encodeURIComponent(r.body.pagination.next_cursor)}`, saToken);
    assert.equal(n.status, 200);
    assert.equal(new Set([...r.body.data, ...n.body.data].map(x => x.id)).size, r.body.data.length + n.body.data.length);
  }
  const legacy = await call('/super-admin/audit-logs?page=1&limit=2', saToken);
  assert.ok(Array.isArray(legacy.body), 'released super admin builds expect an array for page=');
  assert.ok(legacy.headers.get('x-total-count') !== null);
  for (const p of ['/admins?limit=5', '/super-admin/notifications?limit=5', '/super-admin/users?limit=5']) {
    const x = await call(p, saToken);
    assert.equal(x.status, 200, p);
    assert.equal(x.body.success, true, p);
    assert.equal(typeof x.body.pagination.has_more, 'boolean', p);
  }
  const bad = await call('/admins?limit=5&status=deleted-forever', saToken);
  assert.equal(bad.status, 400);
});

test('no connection leaks: 150 requests incl. errors, then the server still answers fast', async () => {
  const paths = ['/cows?limit=5', '/treatments?limit=5&cow_id=bad', '/feed?limit=5', '/milk/all?limit=5&cursor=garbage',
    '/vaccinations?limit=5&cow_id=1', '/tasks?limit=5', '/blocks/xyz/animals?limit=5', `/cows?limit=5&search=${'z'.repeat(150)}`];
  for (let round = 0; round < 5; round++) {
    await Promise.all(Array.from({ length: 30 }, (_, i) => call(paths[i % paths.length], tokenA)));
  }
  // pool max is 15 with an 8 s safety release; a leak would make this wait or time out
  const t0 = Date.now();
  const r = await call('/cows?limit=1', tokenA);
  assert.equal(r.status, 200);
  assert.ok(Date.now() - t0 < 3000, `server slow after burst (${Date.now() - t0} ms) — possible leaked connections`);
});
