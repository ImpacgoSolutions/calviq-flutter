// ============================================================================
// 📄 PAGINATION — one shared utility for every list endpoint
// (PAGINATION_AUDIT.md, CURSOR_PAGINATION_AUDIT.md, BACKEND_API_PAGINATION_AUDIT.md)
// ============================================================================
// OPT-IN and backward compatible: an endpoint paginates only when the request
// carries limit / offset / page / cursor. Without those params the endpoint
// responds exactly as it always has, so released app builds keep working.
//
//   GET /api/treatments?limit=50                       → first page
//   GET /api/treatments?limit=50&cursor=<next_cursor>  → keyset (no OFFSET)
//   GET /api/treatments?limit=50&include_total=true    → first page + total_records
//   GET /api/treatments?limit=50&offset=100 | &page=3  → offset paging (compat)
//
// Response: { success, data: [...], pagination: { limit, has_more, next_cursor,
//   total_records, current_limit, current_offset, current_page, total_pages,
//   has_next, has_previous, next_offset } }
//
// COUNT(*) runs only when it is useful: include_total=true, offset/page mode
// (page numbers need it), or a legacy call to an endpoint that always paged.
// Plain limit / cursor requests never count (total_records: null).
//
// Usage from a route: pass the route's own tenant-scoped db client (from
// getClientDb / the shared pool) — this module never opens connections.

const crypto = require('crypto');
const { AsyncLocalStorage } = require('async_hooks');

const PAGINATION_DEFAULT_LIMIT = 50;
const PAGINATION_MAX_LIMIT = 200;
const SEARCH_MAX_LENGTH = 100;
const FILTER_TEXT_MAX_LENGTH = 100;
// Params that switch an endpoint into paginated mode
const PAGINATION_PARAMS = ['limit', 'offset', 'page', 'cursor'];
// Params that control paging but are not filters (not bound into the cursor)
const CONTROL_PARAMS = [...PAGINATION_PARAMS, 'include_total'];

class PaginationError extends Error {
  constructor(message, code = 'INVALID_PAGINATION') { super(message); this.code = code; }
}

function wantsPagination(query) {
  return PAGINATION_PARAMS.some(k => query[k] !== undefined && query[k] !== '');
}

// ── Cursor (keyset) codec ───────────────────────────────────────────────────
// A cursor is  base64url(JSON {v, s, d, k:[sortValue, id]}) + "." + HMAC.
// The HMAC (server secret) covers the payload AND the request context: tenant
// (token schema/admin), endpoint path, every filter/sort query parameter.
// So a cursor cannot be edited, nor replayed with other filters, another sort,
// another endpoint or another tenant — any mismatch → 400 CURSOR_INVALID and
// the client restarts from page 1. Cursors carry no sensitive data and are
// never used for authorization (every page re-applies the token's tenant).
const requestContext = new AsyncLocalStorage();   // gives the codec the current req
const CURSOR_VERSION = 1;
// Same secret as the JWTs (JWT_SECRET_KEY); read lazily so env is loaded first.
const cursorKey = () => crypto.createHmac('sha256', String(process.env.JWT_SECRET_KEY || 'calviq')).update('calviq-cursor-v1').digest();

// Express middleware: run each request inside its own context.
function requestContextMiddleware(req, res, next) { requestContext.run({ req }, next); }

function cursorBinding() {
  const req = requestContext.getStore()?.req;
  if (!req) return 'no-request-context';
  const filters = Object.keys(req.query || {})
    .filter(k => !CONTROL_PARAMS.includes(k))
    .sort()
    .map(k => `${k}=${Array.isArray(req.query[k]) ? req.query[k].join(',') : req.query[k]}`)
    .join('&');
  const tenant = `${req.schema_name || ''}|${req.admin_id || ''}|${req.superAdminId || ''}`;
  return `${tenant}|${req.baseUrl || ''}${req.path}|${filters}`;
}

function encodeCursor(sort, sortValue, idValue) {
  const payload = Buffer.from(JSON.stringify({ v: CURSOR_VERSION, s: sort.column, d: sort.dir, k: [sortValue, idValue] })).toString('base64url');
  const sig = crypto.createHmac('sha256', cursorKey()).update(payload + '|' + cursorBinding()).digest('base64url').slice(0, 22);
  return `${payload}.${sig}`;
}

function decodeCursor(raw) {
  const bad = () => new PaginationError('cursor is invalid or expired — reload from the first page', 'CURSOR_INVALID');
  const [payload, sig] = String(raw).split('.');
  if (!payload || !sig) throw bad();
  const expected = crypto.createHmac('sha256', cursorKey()).update(payload + '|' + cursorBinding()).digest('base64url').slice(0, 22);
  const a = Buffer.from(sig), b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) throw bad();
  let c;
  try { c = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')); } catch (_) { throw bad(); }
  if (!c || c.v !== CURSOR_VERSION || typeof c.s !== 'string' || !['ASC', 'DESC'].includes(c.d) ||
      !Array.isArray(c.k) || c.k.length !== 2 || c.k[1] === null || c.k[1] === undefined) throw bad();
  return { column: c.s, dir: c.d, sortValue: c.k[0], idValue: c.k[1] };
}

// Uniform 400 for invalid pagination / filter input (`code` lets clients react,
// e.g. CURSOR_INVALID → restart from the first page).
function sendPaginationError(res, err) {
  return res.status(400).json({ success: false, code: err.code || 'INVALID_PAGINATION', message: err.message });
}

// ── Input validation ────────────────────────────────────────────────────────
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

function isValidDate(v) {
  if (!DATE_RE.test(v)) return false;
  const d = new Date(v + 'T00:00:00Z');
  return !isNaN(d) && d.toISOString().slice(0, 10) === v;   // rejects 2026-02-30
}

// Exactly "true" / "false" — the routes compare against the string 'true'.
function parseBoolParam(key, raw) {
  const v = String(raw).trim();
  if (v === 'true') return true;
  if (v === 'false') return false;
  throw new PaginationError(`${key} must be true or false`, 'INVALID_FILTER');
}

// Validates one filter value.
//   type: 'uuid' | 'bool' | 'int' | 'date' | 'text' | [allowed values]
// Returns the normalized value (string; enum → the canonical allowed spelling),
// or undefined when the parameter is absent/empty. Throws INVALID_FILTER.
function validateFilterValue(key, raw, type = 'text') {
  if (raw === undefined || raw === null || raw === '') return undefined;
  if (Array.isArray(raw)) throw new PaginationError(`${key} must be given once`, 'INVALID_FILTER');
  const v = String(raw).trim();
  if (v === '') return undefined;
  if (Array.isArray(type)) {
    const hit = type.find(a => String(a).toLowerCase() === v.toLowerCase());
    if (hit === undefined) throw new PaginationError(`${key} must be one of: ${type.join(', ')}`, 'INVALID_FILTER');
    return String(hit);
  }
  switch (type) {
    case 'uuid':
      if (!UUID_RE.test(v)) throw new PaginationError(`${key} must be a valid id`, 'INVALID_FILTER');
      return v.toLowerCase();
    case 'bool':
      return String(parseBoolParam(key, v));
    case 'int':
      if (!/^-?\d{1,15}$/.test(v)) throw new PaginationError(`${key} must be a whole number`, 'INVALID_FILTER');
      return String(parseInt(v, 10));
    case 'date':
      if (!isValidDate(v)) throw new PaginationError(`${key} must be a valid date (YYYY-MM-DD)`, 'INVALID_FILTER');
      return v;
    case 'text':
      if (v.length > FILTER_TEXT_MAX_LENGTH || /[\u0000-\u001f]/.test(v)) {
        throw new PaginationError(`${key} must be at most ${FILTER_TEXT_MAX_LENGTH} characters of plain text`, 'INVALID_FILTER');
      }
      return v;
    default:
      throw new Error(`unknown filter type ${type}`);
  }
}

// Validates several query parameters at once: validateQuery(req.query, { cow_id: 'uuid', is_read: 'bool' }).
// Use only on the paginated branch so legacy (unpaginated) behaviour is unchanged.
function validateQuery(query, spec) {
  const out = {};
  for (const [key, type] of Object.entries(spec)) out[key] = validateFilterValue(key, query[key], type);
  return out;
}

// Validates pagination params. `force` paginates even without params (for
// endpoints that already paginated by default before this change).
function parsePagination(query, { defaultLimit = PAGINATION_DEFAULT_LIMIT, maxLimit = PAGINATION_MAX_LIMIT, force = false } = {}) {
  const requested = wantsPagination(query);
  if (!force && !requested) return { enabled: false };
  const has = k => query[k] !== undefined && query[k] !== '';
  const int = k => {
    if (Array.isArray(query[k])) throw new PaginationError(`${k} must be given once`);
    const v = String(query[k]).trim();
    if (!/^\d{1,9}$/.test(v)) throw new PaginationError(`${k} must be a non-negative integer`);
    return parseInt(v, 10);
  };
  let limit = has('limit') ? int('limit') : defaultLimit;
  if (limit < 1) throw new PaginationError(`limit must be between 1 and ${maxLimit}`);
  limit = Math.min(limit, maxLimit);
  // A pagination flow is either offset/page OR cursor — never both.
  if (has('cursor') && (has('offset') || has('page'))) {
    throw new PaginationError('use either cursor or offset/page, not both');
  }
  let offset = 0;
  if (has('offset')) offset = int('offset');
  else if (has('page')) {
    const page = int('page');
    if (page < 1) throw new PaginationError('page must be 1 or greater');
    offset = (page - 1) * limit;
  }
  if (has('cursor') && Array.isArray(query.cursor)) throw new PaginationError('cursor must be given once', 'CURSOR_INVALID');
  const cursor = has('cursor') ? decodeCursor(query.cursor) : null;
  // Total only when asked for, for page-number paging, or for a legacy call to
  // a force-paginated endpoint (it always returned a total).
  let includeTotal;
  if (has('include_total')) includeTotal = parseBoolParam('include_total', query.include_total);
  else includeTotal = has('offset') || has('page') || !requested;
  return { enabled: true, limit, offset, cursor, includeTotal };
}

// Validates sort_by / sort_order against an allow-list. Returns the SQL-safe
// column name (as exposed by the list query) and direction.
function parseSort(query, allowed, defaultColumn, defaultDir = 'DESC') {
  const col = query.sort_by ? String(query.sort_by) : defaultColumn;
  if (!allowed.includes(col)) {
    throw new PaginationError(`sort_by must be one of: ${allowed.join(', ')}`);
  }
  const dir = query.sort_order ? String(query.sort_order).toUpperCase() : defaultDir;
  if (!['ASC', 'DESC'].includes(dir)) throw new PaginationError('sort_order must be asc or desc');
  return { column: col, dir };
}

// Appends start_date / end_date (YYYY-MM-DD) conditions on `column`.
function addDateRange(conds, params, column, query) {
  for (const [key, op] of [['start_date', '>='], ['end_date', '<=']]) {
    if (query[key] === undefined || query[key] === '') continue;
    if (Array.isArray(query[key]) || !isValidDate(String(query[key]))) {
      throw new PaginationError(`${key} must be YYYY-MM-DD`);
    }
    params.push(query[key]);
    conds.push(`${column} ${op} $${params.length}::date`);
  }
  if (query.start_date && query.end_date && String(query.start_date) > String(query.end_date)) {
    throw new PaginationError('start_date must be on or before end_date');
  }
}

// Appends a case-insensitive "contains" search across `columns`.
function addSearch(conds, params, columns, term) {
  if (term === undefined || term === null) return;
  if (Array.isArray(term)) throw new PaginationError('search must be given once', 'INVALID_FILTER');
  const t = String(term).trim();
  if (t === '') return;
  if (t.length > SEARCH_MAX_LENGTH) {
    throw new PaginationError(`search must be at most ${SEARCH_MAX_LENGTH} characters`, 'INVALID_FILTER');
  }
  params.push('%' + t.replace(/[\\%_]/g, m => '\\' + m) + '%');
  conds.push('(' + columns.map(c => `${c}::text ILIKE $${params.length}`).join(' OR ') + ')');
}

// Builds the keyset data query (pure; exported for unit tests).
//   baseSql : "SELECT <columns> FROM ... WHERE ..." (no ORDER BY / LIMIT)
//   sort    : { column, dir } — column must be an output column of baseSql
//   idColumn: unique tie-breaker output column (deterministic order)
// Cursor mode compares the composite (sort column, id) in their NATIVE types as
// a row value, so Postgres seeks straight to the cursor in a (…, sort DESC,
// id DESC) index — no OFFSET, no skipped/duplicated rows on equal timestamps.
function buildPageQuery({ baseSql, params, sort, idColumn = 'id', pg }) {
  const q = s => '"' + s.replace(/"/g, '""') + '"';
  const sc = `_p.${q(sort.column)}`, ic = `_p.${q(idColumn)}`;
  // Postgres' default NULL placement (DESC → NULLS FIRST, ASC → NULLS LAST)
  // matches the existing ORDER BY clauses and btree (col DESC, id DESC) indexes.
  const nullsFirst = sort.dir === 'DESC';
  const nulls = nullsFirst ? 'NULLS FIRST' : 'NULLS LAST';
  const cmp = sort.dir === 'DESC' ? '<' : '>';
  const dataParams = params.slice();
  let where = '';
  if (pg.cursor) {
    // the cursor must belong to this exact sort (it is also HMAC-bound to it)
    if (pg.cursor.column !== sort.column || pg.cursor.dir !== sort.dir) {
      throw new PaginationError('cursor does not match the requested sort — reload from the first page', 'CURSOR_INVALID');
    }
    const { sortValue: sv, idValue: iv } = pg.cursor;
    dataParams.push(iv);
    const ip = `$${dataParams.length}`;
    if (sv === null) {
      // still inside the NULL group (first for DESC, last for ASC)
      where = `WHERE ((${sc} IS NULL AND ${ic} ${cmp} ${ip})` + (nullsFirst ? ` OR ${sc} IS NOT NULL)` : ')');
    } else {
      dataParams.push(sv);
      const sp = `$${dataParams.length}`;
      // row comparison = indexable seek; NULL sort values are excluded by it
      // (already passed for DESC/NULLS FIRST) or added back for ASC/NULLS LAST
      where = `WHERE ((${sc}, ${ic}) ${cmp} (${sp}, ${ip})` + (nullsFirst ? ')' : ` OR ${sc} IS NULL)`);
    }
  }
  // limit + 1 → tells whether another page exists without a COUNT
  dataParams.push(pg.limit + 1);
  let sql = `SELECT _p.*, ${sc}::text AS "__sort_key", ${ic}::text AS "__id_key"
    FROM (${baseSql}) _p ${where}
    ORDER BY ${sc} ${sort.dir} ${nulls}, ${ic} ${sort.dir}
    LIMIT $${dataParams.length}`;
  // OFFSET only for explicit offset/page requests — never with a cursor
  if (!pg.cursor && pg.offset > 0) { dataParams.push(pg.offset); sql += ` OFFSET $${dataParams.length}`; }
  return { sql, params: dataParams };
}

// Runs a paginated list query on the caller's client (see buildPageQuery).
// Fetches limit+1 rows; the cursor is made from the last RETURNED row.
async function runPaginatedQuery(db, { baseSql, params, sort, idColumn = 'id', pg }) {
  const page = buildPageQuery({ baseSql, params, sort, idColumn, pg });
  const withTotal = !pg.cursor && pg.includeTotal !== false;
  const [dataRes, countRes] = await Promise.all([
    db.query(page.sql, page.params),
    withTotal ? db.query(`SELECT COUNT(*)::int AS total FROM (${baseSql}) _c`, params) : null,
  ]);
  const hasNext = dataRes.rows.length > pg.limit;
  const rows = dataRes.rows.slice(0, pg.limit);
  const last = rows[rows.length - 1];
  const nextCursor = hasNext && last ? encodeCursor(sort, last.__sort_key, last.__id_key) : null;
  for (const r of rows) { delete r.__sort_key; delete r.__id_key; }
  const total = withTotal ? countRes.rows[0].total : null;
  return {
    rows,
    pagination: {
      // standard keys
      limit: pg.limit,
      has_more: hasNext,
      next_cursor: nextCursor,
      // existing keys (kept for compatibility); total only when computed
      total_records: total,
      current_limit: pg.limit,
      current_offset: pg.cursor ? null : pg.offset,
      current_page: pg.cursor ? null : Math.floor(pg.offset / pg.limit) + 1,
      total_pages: total === null ? null : Math.max(1, Math.ceil(total / pg.limit)),
      has_next: hasNext,
      has_previous: pg.offset > 0 || !!pg.cursor,
      next_offset: hasNext && !pg.cursor ? pg.offset + pg.limit : null,
    },
  };
}

// Sends the standard paginated envelope; `extra` keeps legacy top-level keys.
function sendPage(res, result, extra = {}) {
  res.json({ success: true, ...extra, data: result.rows, pagination: result.pagination });
}

function isPaginationError(err) { return err instanceof PaginationError; }

// One-call opt-in pagination for list endpoints.
// If the request has no pagination params it does nothing and returns false,
// so the endpoint's legacy code runs unchanged. Otherwise it validates and
// applies the common filters, sends the standard paginated response (or a 400
// for bad params) and returns true.
//   sql      : "SELECT <cols> FROM ... WHERE <tenant/legacy conditions>"
//   params   : values for the placeholders already in `sql`
//   sort     : allowed sort columns (output columns); first = default
//   sortDir  : default direction (DESC)
//   search   : columns for ?search=
//   date     : column for ?start_date / ?end_date
//   filters  : { queryParam: 'sql column' | { col, type } } exact-match filters;
//              type as in validateFilterValue (default 'text')
//   pathIds  : values from the URL path that must be valid UUIDs (e.g. req.params.id)
//   extra    : (rows) => legacy top-level keys to keep in the response
//   summarySelect : optional SQL aggregate list computed over the SAME filtered
//                   rows (e.g. "AVG(x) AS avg_x") → returned as `summary` on page 1
async function pageIfRequested(req, res, db, { sql, params = [], sort, sortDir = 'DESC', search, date, filters = {}, pathIds = [], extra, defaultLimit, summarySelect }) {
  if (!wantsPagination(req.query)) return false;
  try {
    const pg = parsePagination(req.query, defaultLimit ? { defaultLimit } : undefined);
    for (const id of pathIds) {
      if (!UUID_RE.test(String(id))) throw new PaginationError('the id in the URL is not valid', 'INVALID_FILTER');
    }
    const conds = [];
    const p = params.slice();
    for (const [qp, def] of Object.entries(filters)) {
      const { col, type } = typeof def === 'string' ? { col: def, type: 'text' } : def;
      const v = validateFilterValue(qp, req.query[qp], type);
      if (v === undefined) continue;
      p.push(v);
      conds.push(`${col}::text = $${p.length}::text`);
    }
    if (search) addSearch(conds, p, search, req.query.search);
    if (date) addDateRange(conds, p, `(${date})::date`, req.query);
    // Filters reference OUTPUT column names of `sql` (it is wrapped as _f);
    // Postgres pushes these predicates down into the inner query.
    const baseSql = conds.length ? `SELECT * FROM (${sql}) _f WHERE ${conds.join(' AND ')}` : sql;
    const s = parseSort(req.query, sort, sort[0], sortDir);
    const result = await runPaginatedQuery(db, { baseSql, params: p, sort: s, pg });
    const more = extra ? extra(result.rows) : {};
    if (summarySelect && !pg.cursor) {   // first page only
      more.summary = (await db.query(`SELECT ${summarySelect} FROM (${baseSql}) _s`, p)).rows[0];
    }
    sendPage(res, result, more);
  } catch (err) {
    if (isPaginationError(err)) sendPaginationError(res, err);
    else { console.error('pagination error:', err.message); res.status(500).json({ success: false, message: err.message }); }
  }
  return true;
}

module.exports = {
  PAGINATION_DEFAULT_LIMIT, PAGINATION_MAX_LIMIT, SEARCH_MAX_LENGTH, PAGINATION_PARAMS, CONTROL_PARAMS,
  PaginationError, isPaginationError, sendPaginationError,
  wantsPagination, parsePagination, parseSort, addDateRange, addSearch,
  validateFilterValue, validateQuery, isValidDate,
  encodeCursor, decodeCursor, requestContext, requestContextMiddleware,
  buildPageQuery, runPaginatedQuery, sendPage, pageIfRequested,
};
