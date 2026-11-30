// Unit tests for utils/pagination.js — no database or server needed.
//   npm test            (node --test test/*.unit.test.js)
process.env.JWT_SECRET_KEY = process.env.JWT_SECRET_KEY || 'unit-test-secret';
const test = require('node:test');
const assert = require('node:assert/strict');
const P = require('../utils/pagination');

// Run fn inside a fake request context (tenant / path / query), like Express would.
const inReq = (req, fn) => P.requestContext.run({ req: { baseUrl: '', path: '/api/x', query: {}, schema_name: 'farm_a', admin_id: 'A', ...req } }, fn);
const throwsCode = (fn, code) => assert.throws(fn, e => e instanceof P.PaginationError && e.code === code);

test('limit: default 50, cap 200, min 1, integers only', () => {
  assert.equal(P.parsePagination({}).enabled, false);
  assert.equal(P.parsePagination({ limit: '' }).enabled, false);
  assert.equal(P.parsePagination({ limit: '20' }).limit, 20);
  assert.equal(P.parsePagination({ cursor: undefined, page: '1' }).limit, 50);
  assert.equal(P.parsePagination({ limit: '5000' }).limit, 200);
  for (const bad of ['0', '-1', 'abc', '1.5', '1e3', '9999999999']) throwsCode(() => P.parsePagination({ limit: bad }), 'INVALID_PAGINATION');
  throwsCode(() => P.parsePagination({ limit: ['10', '20'] }), 'INVALID_PAGINATION');
});

test('offset / page / cursor rules', () => {
  assert.equal(P.parsePagination({ limit: '10', page: '3' }).offset, 20);
  assert.equal(P.parsePagination({ limit: '10', offset: '7' }).offset, 7);
  throwsCode(() => P.parsePagination({ limit: '10', page: '0' }), 'INVALID_PAGINATION');
  throwsCode(() => P.parsePagination({ cursor: 'x.y', offset: '10' }), 'INVALID_PAGINATION');
});

test('include_total: only when asked, for page/offset, or legacy force calls', () => {
  assert.equal(P.parsePagination({ limit: '10' }).includeTotal, false);
  assert.equal(P.parsePagination({ limit: '10', include_total: 'true' }).includeTotal, true);
  assert.equal(P.parsePagination({ limit: '10', include_total: 'false' }).includeTotal, false);
  assert.equal(P.parsePagination({ limit: '10', page: '1' }).includeTotal, true);
  assert.equal(P.parsePagination({ limit: '10', offset: '0' }).includeTotal, true);
  assert.equal(P.parsePagination({}, { force: true }).includeTotal, true);        // legacy call to a force endpoint
  assert.equal(P.parsePagination({ include_total: 'true' }).enabled, false);     // alone it does not enable paging
  throwsCode(() => P.parsePagination({ limit: '10', include_total: 'yes' }), 'INVALID_FILTER');
});

test('cursor round-trip, tamper and replay protection', () => {
  const sort = { column: 'entry_date', dir: 'DESC' };
  const cur = inReq({ query: { status: 'active' } }, () => P.encodeCursor(sort, '2026-11-01', 'id-1'));
  // same tenant, endpoint and filters → decodes (control params like limit / include_total do not matter)
  const d = inReq({ query: { status: 'active', limit: '9', include_total: 'true' } }, () => P.decodeCursor(cur));
  assert.deepEqual(d, { column: 'entry_date', dir: 'DESC', sortValue: '2026-11-01', idValue: 'id-1' });
  // replay with another filter / tenant / endpoint → rejected
  throwsCode(() => inReq({ query: { status: 'dry' } }, () => P.decodeCursor(cur)), 'CURSOR_INVALID');
  throwsCode(() => inReq({ query: { status: 'active' }, schema_name: 'farm_b' }, () => P.decodeCursor(cur)), 'CURSOR_INVALID');
  throwsCode(() => inReq({ query: { status: 'active' }, admin_id: 'B' }, () => P.decodeCursor(cur)), 'CURSOR_INVALID');
  throwsCode(() => inReq({ query: { status: 'active' }, path: '/api/y' }, () => P.decodeCursor(cur)), 'CURSOR_INVALID');
  // edited payload (forged key) with the old signature → rejected
  const [payload, sig] = cur.split('.');
  const forged = Buffer.from(JSON.stringify({ v: 1, s: 'entry_date', d: 'DESC', k: ['2099-01-01', 'id-1'] })).toString('base64url');
  throwsCode(() => inReq({ query: { status: 'active' } }, () => P.decodeCursor(`${forged}.${sig}`)), 'CURSOR_INVALID');
  // garbage / unsigned
  for (const bad of ['', 'abc', payload, `${payload}.`, '.sig', '!!!.###']) {
    throwsCode(() => inReq({ query: { status: 'active' } }, () => P.decodeCursor(bad)), 'CURSOR_INVALID');
  }
});

test('keyset query: no OFFSET with a cursor, limit+1, tie-breaker, NULL handling', () => {
  const pg = { limit: 50, offset: 0, cursor: null };
  const first = P.buildPageQuery({ baseSql: 'SELECT * FROM t WHERE admin_id = $1', params: ['A'], sort: { column: 'entry_date', dir: 'DESC' }, pg });
  assert.match(first.sql, /ORDER BY _p\."entry_date" DESC NULLS FIRST, _p\."id" DESC/);
  assert.doesNotMatch(first.sql, /OFFSET/);
  assert.deepEqual(first.params, ['A', 51]);                          // limit + 1

  const withCursor = P.buildPageQuery({ baseSql: 'SELECT * FROM t WHERE admin_id = $1', params: ['A'],
    sort: { column: 'entry_date', dir: 'DESC' }, pg: { limit: 50, offset: 0, cursor: { column: 'entry_date', dir: 'DESC', sortValue: '2026-11-01', idValue: 'u1' } } });
  assert.match(withCursor.sql, /\(_p\."entry_date", _p\."id"\) < \(\$3, \$2\)/);   // composite row comparison
  assert.doesNotMatch(withCursor.sql, /OFFSET/);
  assert.deepEqual(withCursor.params, ['A', 'u1', '2026-11-01', 51]);

  // ASC: NULLs come last and must be added back after the row comparison
  const asc = P.buildPageQuery({ baseSql: 'SELECT * FROM t', params: [], sort: { column: 'd', dir: 'ASC' },
    pg: { limit: 10, offset: 0, cursor: { column: 'd', dir: 'ASC', sortValue: '2026-01-01', idValue: 'u' } } });
  assert.match(asc.sql, /> \(\$2, \$1\) OR _p\."d" IS NULL\)/);
  // cursor sitting in the NULL group (DESC → NULLS FIRST)
  const nullGroup = P.buildPageQuery({ baseSql: 'SELECT * FROM t', params: [], sort: { column: 'd', dir: 'DESC' },
    pg: { limit: 10, offset: 0, cursor: { column: 'd', dir: 'DESC', sortValue: null, idValue: 'u' } } });
  assert.match(nullGroup.sql, /_p\."d" IS NULL AND _p\."id" < \$1\) OR _p\."d" IS NOT NULL/);

  // explicit offset paging still supported (compat), cursor + other sort rejected
  const off = P.buildPageQuery({ baseSql: 'SELECT * FROM t', params: [], sort: { column: 'd', dir: 'DESC' }, pg: { limit: 10, offset: 30, cursor: null } });
  assert.match(off.sql, /OFFSET \$2/);
  throwsCode(() => P.buildPageQuery({ baseSql: 'SELECT * FROM t', params: [], sort: { column: 'other', dir: 'DESC' },
    pg: { limit: 10, offset: 0, cursor: { column: 'd', dir: 'DESC', sortValue: 'x', idValue: 'u' } } }), 'CURSOR_INVALID');
});

test('sort column identifiers are quoted, never raw client text', () => {
  const q = P.buildPageQuery({ baseSql: 'SELECT 1', params: [], sort: { column: 'a"; DROP TABLE x; --', dir: 'DESC' }, pg: { limit: 1, offset: 0, cursor: null } });
  assert.match(q.sql, /_p\."a""; DROP TABLE x; --"/);
  throwsCode(() => P.parseSort({ sort_by: 'password_hash' }, ['created_at'], 'created_at'), 'INVALID_PAGINATION');
  throwsCode(() => P.parseSort({ sort_order: 'sideways' }, ['created_at'], 'created_at'), 'INVALID_PAGINATION');
  assert.deepEqual(P.parseSort({ sort_order: 'asc' }, ['created_at'], 'created_at'), { column: 'created_at', dir: 'ASC' });
});

test('runPaginatedQuery: has_more from limit+1, cursor from last RETURNED row, COUNT only when asked', async () => {
  const calls = [];
  const rows = n => Array.from({ length: n }, (_, i) => ({ id: `id${i}`, d: `2026-01-${String(30 - i).padStart(2, '0')}`, __sort_key: `2026-01-${String(30 - i).padStart(2, '0')}`, __id_key: `id${i}` }));
  const db = { query: async (sql, params) => { calls.push(sql); return /COUNT\(\*\)/.test(sql) ? { rows: [{ total: 123 }] } : { rows: rows(params[params.length - 1]) }; } };
  const sort = { column: 'd', dir: 'DESC' };
  await inReq({}, async () => {
    const r = await P.runPaginatedQuery(db, { baseSql: 'SELECT * FROM t', params: [], sort, pg: { limit: 3, offset: 0, cursor: null, includeTotal: false } });
    assert.equal(r.rows.length, 3);                       // extra row not returned
    assert.equal(r.pagination.has_more, true);
    assert.equal(r.pagination.total_records, null);
    assert.equal(calls.filter(s => /COUNT/.test(s)).length, 0);
    assert.equal(P.decodeCursor(r.pagination.next_cursor).idValue, 'id2');   // last returned, not the extra
    assert.ok(!('__sort_key' in r.rows[0]));
    calls.length = 0;
    const t = await P.runPaginatedQuery(db, { baseSql: 'SELECT * FROM t', params: [], sort, pg: { limit: 3, offset: 0, cursor: null, includeTotal: true } });
    assert.equal(t.pagination.total_records, 123);
    assert.equal(calls.filter(s => /COUNT/.test(s)).length, 1);
  });
  // last page
  const short = { query: async () => ({ rows: rows(2) }) };
  await inReq({}, async () => {
    const r = await P.runPaginatedQuery(short, { baseSql: 'SELECT * FROM t', params: [], sort, pg: { limit: 3, offset: 0, cursor: null, includeTotal: false } });
    assert.equal(r.pagination.has_more, false);
    assert.equal(r.pagination.next_cursor, null);
  });
});

test('filter validation: uuid, bool, int, date, text, enum', () => {
  const v = P.validateFilterValue;
  assert.equal(v('cow_id', '0D3A9B7C-1234-4ABC-8DEF-0123456789AB', 'uuid'), '0d3a9b7c-1234-4abc-8def-0123456789ab');
  for (const bad of ['1', "1' OR '1'='1", '0d3a9b7c-1234-4abc-8def-0123456789a']) throwsCode(() => v('cow_id', bad, 'uuid'), 'INVALID_FILTER');
  assert.equal(v('is_read', 'true', 'bool'), 'true');
  for (const bad of ['yes', '1', 'TRUE ']) if (bad.trim() !== 'true') throwsCode(() => v('is_read', bad, 'bool'), 'INVALID_FILTER');
  assert.equal(v('n', '42', 'int'), '42');
  throwsCode(() => v('n', '4.2', 'int'), 'INVALID_FILTER');
  assert.equal(v('d', '2026-11-26', 'date'), '2026-11-26');
  for (const bad of ['2026-02-30', '26-11-2026', '2026-13-01']) throwsCode(() => v('d', bad, 'date'), 'INVALID_FILTER');
  assert.equal(v('status', 'Lactating', 'text'), 'Lactating');
  throwsCode(() => v('status', 'x'.repeat(101), 'text'), 'INVALID_FILTER');
  throwsCode(() => v('status', 'a\u0000b', 'text'), 'INVALID_FILTER');
  assert.equal(v('w', 'SOON', ['overdue', 'soon', 'later']), 'soon');
  throwsCode(() => v('w', 'never', ['overdue', 'soon', 'later']), 'INVALID_FILTER');
  throwsCode(() => v('status', ['a', 'b'], 'text'), 'INVALID_FILTER');
  assert.equal(v('status', '', 'uuid'), undefined);
  assert.equal(v('status', undefined, 'uuid'), undefined);
  assert.deepEqual(P.validateQuery({ a: 'true' }, { a: 'bool', b: 'uuid' }), { a: 'true', b: undefined });
});

test('search: parameterized, wildcard-escaped, max 100 characters', () => {
  const conds = [], params = [];
  P.addSearch(conds, params, ['tag_number', 'breed'], "50%_off' OR 1=1 --");
  assert.deepEqual(params, ["%50\\%\\_off' OR 1=1 --%"]);
  assert.equal(conds[0], '(tag_number::text ILIKE $1 OR breed::text ILIKE $1)');
  throwsCode(() => P.addSearch([], [], ['x'], 'y'.repeat(101)), 'INVALID_FILTER');
  const c2 = [], p2 = []; P.addSearch(c2, p2, ['x'], '   '); assert.equal(c2.length, 0);
});

test('date range: strict YYYY-MM-DD, ordered', () => {
  const conds = [], params = [];
  P.addDateRange(conds, params, 'entry_date', { start_date: '2026-11-01', end_date: '2026-11-26' });
  assert.deepEqual(params, ['2026-11-01', '2026-11-26']);
  assert.equal(conds.join(' AND '), 'entry_date >= $1::date AND entry_date <= $2::date');
  throwsCode(() => P.addDateRange([], [], 'd', { start_date: '2026-11-31' }), 'INVALID_PAGINATION');
  throwsCode(() => P.addDateRange([], [], 'd', { start_date: "2026-11-01'; --" }), 'INVALID_PAGINATION');
  throwsCode(() => P.addDateRange([], [], 'd', { start_date: '2026-11-26', end_date: '2026-11-01' }), 'INVALID_PAGINATION');
});

test('pageIfRequested: legacy passthrough, standard envelope, 400 on bad input', async () => {
  const mkRes = () => { const r = { code: 200, body: null }; r.status = c => { r.code = c; return r; }; r.json = b => { r.body = b; return r; }; return r; };
  const db = { query: async (sql, params) => (/COUNT/.test(sql) ? { rows: [{ total: 1 }] } : { rows: [{ id: 'u1', created_at: '2026-01-01', __sort_key: '2026-01-01', __id_key: 'u1' }] }) };
  const opts = { sql: 'SELECT * FROM t WHERE admin_id = $1', params: ['A'], sort: ['created_at'], filters: { is_active: { col: 'is_active', type: 'bool' }, status: 'status' }, pathIds: [] };
  // no paging params → not handled (legacy code runs)
  let res = mkRes();
  assert.equal(await inReq({ query: {} }, () => P.pageIfRequested({ query: {} }, res, db, opts)), false);
  // standard envelope
  res = mkRes();
  await inReq({ query: { limit: '10' } }, () => P.pageIfRequested({ query: { limit: '10' } }, res, db, opts));
  assert.equal(res.code, 200);
  assert.equal(res.body.success, true);
  assert.deepEqual(Object.keys(res.body.pagination).slice(0, 3), ['limit', 'has_more', 'next_cursor']);
  assert.equal(res.body.pagination.next_cursor, null);
  // invalid bool filter / invalid path id → 400 INVALID_FILTER
  res = mkRes();
  await inReq({}, () => P.pageIfRequested({ query: { limit: '10', is_active: 'maybe' } }, res, db, opts));
  assert.equal(res.code, 400); assert.equal(res.body.code, 'INVALID_FILTER');
  res = mkRes();
  await inReq({}, () => P.pageIfRequested({ query: { limit: '10' } }, res, db, { ...opts, pathIds: ['not-a-uuid'] }));
  assert.equal(res.code, 400); assert.equal(res.body.code, 'INVALID_FILTER');
});
