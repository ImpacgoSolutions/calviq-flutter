// Performance monitoring (ARCHITECTURE_AUDIT.md, component 12 / A2).
//
// In-process, no new dependency or infrastructure. Collects:
//   • REST API: per route pattern — count, p50/p95/p99/max latency, 4xx/5xx
//   • PostgreSQL: statement count and latency (farm connections + shared pool),
//     slow-query log (route + parameter-free SQL fingerprint, never values)
//   • connection pool: total / idle / waiting, time spent waiting for a connection
//   • process: memory, event-loop delay, uptime
// Exposed (super admin only) by GET /api/super-admin/metrics, together with export
// job, database and cache figures gathered on request.
//
// Privacy: no request bodies, query strings, parameters, tokens, user or farm
// identities are recorded — only route patterns ("/api/cows/:id"), status codes,
// timings and normalized SQL text with literals replaced by "?".

const { AsyncLocalStorage } = require('async_hooks');
const { monitorEventLoopDelay } = require('perf_hooks');
const os = require('os');

const WINDOW_MS = 15 * 60 * 1000;
const RING = 2000;                 // latency samples kept per route (for percentiles)
const SLOW_LOG_SIZE = 100;
const slowMs = () => Math.max(1, parseInt(process.env.SLOW_QUERY_MS, 10) || 500);

const als = new AsyncLocalStorage();
const startedAt = Date.now();
const routes = new Map();          // "GET /api/cows/:id" -> stats
const db = { count: 0, errors: 0, total_ms: 0, max_ms: 0, samples: [] };
const slowLog = [];
const pool = { acquire_samples: [], waits: 0, max_waiting: 0 };
// Sampled every 10 ms; reported values are the delay BEYOND that interval
// (on Windows the OS timer granularity, ~15 ms, still shows up as a baseline).
const LOOP_RES_MS = 10;
const loop = monitorEventLoopDelay({ resolution: LOOP_RES_MS });
loop.enable();

// Bounded sample buffer: amortized O(1) (trims in chunks instead of on every push)
function ring(arr, v, n = RING) { arr.push(v); if (arr.length > n * 1.25) arr.splice(0, arr.length - n); }
function pct(sorted, p) { return sorted.length ? +sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * p))].toFixed(1) : null; }
function summarize(samples, since) {
  const ms = samples.filter(s => !since || s.t >= since).map(s => s.ms).sort((a, b) => a - b);
  return { n: ms.length, p50: pct(ms, 0.5), p95: pct(ms, 0.95), p99: pct(ms, 0.99), max: ms.length ? +ms[ms.length - 1].toFixed(1) : null };
}

// SQL without values: string/number literals → ?, whitespace collapsed, $n kept.
function fingerprint(sql) {
  return String(sql || '')
    .replace(/'(?:[^']|'')*'/g, '?')
    .replace(/\b\d+(\.\d+)?\b/g, '?')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 300);
}

// ── REST API ────────────────────────────────────────────────────────────────
function requestMiddleware(req, res, next) {
  const t0 = process.hrtime.bigint();
  const store = { route: null };
  res.on('finish', () => {
    const ms = Number(process.hrtime.bigint() - t0) / 1e6;
    const pattern = req.route ? `${req.baseUrl || ''}${req.route.path}` : (res.statusCode === 404 ? '(unmatched)' : '(middleware)');
    const key = `${req.method} ${pattern}`;
    let r = routes.get(key);
    if (!r) routes.set(key, (r = { count: 0, s4xx: 0, s5xx: 0, total_ms: 0, samples: [] }));
    r.count++; r.total_ms += ms;
    if (res.statusCode >= 500) r.s5xx++; else if (res.statusCode >= 400) r.s4xx++;
    ring(r.samples, { t: Date.now(), ms, s: res.statusCode });
  });
  als.run(store, () => {
    // route pattern for slow-query attribution, once Express matched the route
    Object.defineProperty(store, 'route', { get: () => (req.route ? `${req.method} ${req.baseUrl || ''}${req.route.path}` : `${req.method} (before routing)`) });
    next();
  });
}

// ── PostgreSQL ──────────────────────────────────────────────────────────────
function recordQuery(sql, ms, error) {
  db.count++; db.total_ms += ms; if (ms > db.max_ms) db.max_ms = ms;
  if (error) db.errors++;
  ring(db.samples, { t: Date.now(), ms }, 5000);
  if (ms >= slowMs()) {
    const store = als.getStore();
    const entry = { at: new Date().toISOString(), ms: +ms.toFixed(1), route: store ? store.route : '(background)', sql: fingerprint(sql), error: error ? String(error.code || 'error') : undefined };
    ring(slowLog, entry, SLOW_LOG_SIZE);
    console.warn(`🐢 slow query ${entry.ms} ms [${entry.route}] ${entry.sql.slice(0, 160)}`);
  }
}

// Wraps a pg Pool: times pool.query() and the wait for pool.connect().
function instrumentPool(p) {
  const origQuery = p.query.bind(p);
  p.query = function (...args) {
    if (typeof args[args.length - 1] === 'function') return origQuery(...args); // callback style: untouched
    const t0 = process.hrtime.bigint();
    const sql = typeof args[0] === 'string' ? args[0] : args[0] && args[0].text;
    return origQuery(...args).then(
      r => { recordQuery(sql, Number(process.hrtime.bigint() - t0) / 1e6); return r; },
      e => { recordQuery(sql, Number(process.hrtime.bigint() - t0) / 1e6, e); throw e; });
  };
  const origConnect = p.connect.bind(p);
  p.connect = function (...args) {
    if (typeof args[0] === 'function') return origConnect(...args);
    const t0 = process.hrtime.bigint();
    if (p.waitingCount > 0) pool.waits++;
    pool.max_waiting = Math.max(pool.max_waiting, p.waitingCount);
    return origConnect(...args).then(c => { ring(pool.acquire_samples, { t: Date.now(), ms: Number(process.hrtime.bigint() - t0) / 1e6 }); return c; });
  };
  pool.ref = p;
  return p;
}

// For tenantDb: wraps one client's query() with timing.
function timeClientQuery(run, sql) {
  const t0 = process.hrtime.bigint();
  const p = run();
  if (!p || typeof p.then !== 'function') return p;
  return p.then(
    r => { recordQuery(sql, Number(process.hrtime.bigint() - t0) / 1e6); return r; },
    e => { recordQuery(sql, Number(process.hrtime.bigint() - t0) / 1e6, e); throw e; });
}

// ── Host (the machine running this API) ─────────────────────────────────────
// CPU % is measured between two snapshots (first call: since process start).
let cpuPrev = null;
function cpuTimes() { return os.cpus().reduce((a, c) => { for (const k in c.times) a[k] = (a[k] || 0) + c.times[k]; return a; }, {}); }
function host() {
  const now = cpuTimes();
  let cpu = null;
  if (cpuPrev) {
    const busy = (now.user + now.nice + now.sys + now.irq) - (cpuPrev.user + cpuPrev.nice + cpuPrev.sys + cpuPrev.irq);
    const total = busy + (now.idle - cpuPrev.idle);
    cpu = total > 0 ? +(100 * busy / total).toFixed(1) : null;
  }
  cpuPrev = now;
  const proc = process.cpuUsage();
  return {
    hostname_hash: require('crypto').createHash('sha1').update(os.hostname()).digest('hex').slice(0, 8), // identifies the instance, not the host name
    platform: os.platform(), cpus: os.cpus().length,
    cpu_percent_since_last: cpu,
    load_avg: os.platform() === 'win32' ? null : os.loadavg().map(v => +v.toFixed(2)),
    mem_total_mb: Math.round(os.totalmem() / 1048576), mem_free_mb: Math.round(os.freemem() / 1048576),
    mem_used_percent: +(100 * (1 - os.freemem() / os.totalmem())).toFixed(1),
    process_cpu_seconds: +((proc.user + proc.system) / 1e6).toFixed(1),
    uptime_hours: +(os.uptime() / 3600).toFixed(1),
  };
}

// ── Snapshot ────────────────────────────────────────────────────────────────
function snapshot({ top = 25 } = {}) {
  const since = Date.now() - WINDOW_MS;
  const list = [...routes.entries()].map(([route, r]) => {
    const w = summarize(r.samples, since);
    const recent = r.samples.filter(s => s.t >= since);
    return { route, count: r.count, errors_4xx: r.s4xx, errors_5xx: r.s5xx, avg_ms: +(r.total_ms / r.count).toFixed(1),
      window: { ...w, errors_5xx: recent.filter(s => s.s >= 500).length } };
  });
  const allRecent = [...routes.values()].flatMap(r => r.samples.filter(s => s.t >= since));
  const totals = { requests: list.reduce((s, r) => s + r.count, 0), errors_5xx: list.reduce((s, r) => s + r.errors_5xx, 0), errors_4xx: list.reduce((s, r) => s + r.errors_4xx, 0) };
  const p = pool.ref;
  const mem = process.memoryUsage();
  return {
    generated_at: new Date().toISOString(),
    uptime_s: Math.round((Date.now() - startedAt) / 1000),
    window_minutes: WINDOW_MS / 60000,
    api: {
      ...totals,
      window: { ...summarize(allRecent.map(s => ({ t: s.t, ms: s.ms }))), requests_per_min: +(allRecent.length / (WINDOW_MS / 60000)).toFixed(1),
        error_rate: allRecent.length ? +(allRecent.filter(s => s.s >= 500).length / allRecent.length).toFixed(4) : 0 },
      slowest_routes: list.filter(r => r.window.n > 0).sort((a, b) => (b.window.p95 || 0) - (a.window.p95 || 0)).slice(0, top),
      busiest_routes: [...list].sort((a, b) => b.count - a.count).slice(0, top),
      failing_routes: list.filter(r => r.errors_5xx > 0).sort((a, b) => b.errors_5xx - a.errors_5xx).slice(0, top),
    },
    db: {
      statements: db.count, errors: db.errors, avg_ms: db.count ? +(db.total_ms / db.count).toFixed(2) : null, max_ms: +db.max_ms.toFixed(1),
      window: summarize(db.samples, since), slow_threshold_ms: slowMs(),
      slow_queries: [...slowLog].reverse(),
    },
    pool: p ? { max: p.options.max, total: p.totalCount, idle: p.idleCount, waiting: p.waitingCount, max_waiting_seen: pool.max_waiting,
      acquires_that_waited: pool.waits, acquire: summarize(pool.acquire_samples, since) } : null,
    host: host(),
    process: { rss_mb: +(mem.rss / 1048576).toFixed(1), heap_used_mb: +(mem.heapUsed / 1048576).toFixed(1),
      event_loop_delay_ms: { p50: lag(loop.percentile(50)), p99: lag(loop.percentile(99)), max: lag(loop.max) } },
  };
}

function lag(ns) { return +Math.max(0, ns / 1e6 - LOOP_RES_MS).toFixed(2); }

function reset() { routes.clear(); db.count = db.errors = db.total_ms = db.max_ms = 0; db.samples.length = 0; slowLog.length = 0; pool.acquire_samples.length = 0; pool.waits = pool.max_waiting = 0; loop.reset(); }

module.exports = { requestMiddleware, instrumentPool, timeClientQuery, recordQuery, snapshot, fingerprint, reset };
