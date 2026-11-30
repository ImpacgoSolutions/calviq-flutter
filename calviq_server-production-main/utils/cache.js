// Redis response cache — centralized cache-aside layer (docs/REDIS.md; benchmark: docs/benchmarks/redis-local.md).
//
// OFF unless REDIS_ENABLED=true. Settings come only from the environment:
//   REDIS_HOST, REDIS_PORT, REDIS_PASSWORD, REDIS_DB, REDIS_TLS,
//   REDIS_DEFAULT_TTL, REDIS_MAX_CONNECTIONS   (see .env.test.example)
// When off, every function below is a no-op / bypass: the API behaves exactly as before.
// PostgreSQL stays the source of truth; Redis only holds copies of GET responses.
//
// Keys:  calviq:v1:{epoch}:t:{schema}:{gen}:{path}:{queryHash}     (farm data)
//        calviq:v1:{epoch}:g:{gen}:{path}:{queryHash}               (super admin, global)
//  • schema comes only from the verified token (req.schema_name), never from the client
//  • gen   = per-farm generation counter. It is bumped after every COMMITTED write of
//            that farm (create, update, delete, bulk — utils/tenantDb.js → bump()), which
//            makes every older key of that farm unreachable at once: no SCAN, no FLUSH.
//            Readers read gen BEFORE querying PostgreSQL, so a result computed before a
//            commit is stored under the old generation and is never served afterwards.
//  • epoch = global counter, bumped when Redis comes back after an outage (writes made
//            during the outage could not bump their farm's generation).
// Counters start from a timestamp-based value, so a counter that is evicted and
// re-created can never reuse an older value.
//
// Failure policy: 150 ms command timeout, no retries per request, circuit breaker (30 s)
// → straight to PostgreSQL. The API never fails because of Redis.

const crypto = require('crypto');
const zlib = require('zlib');

const P = 'calviq:v1';
const EPOCH_KEY = `${P}:epoch`;
const genKey = scope => `${P}:gen:${scope}`;
const OP_TIMEOUT_MS = 150;
const BREAKER_MS = 30000;
const MAX_BYTES = 1024 * 1024;        // responses larger than this are never cached
const COMPRESS_MIN = 16 * 1024;       // gzip only payloads where it pays off
const NOT_FOUND_PREFIX = '#404:';     // negative cache marker (JSON bodies never start with '#')
const isGzip = b => Buffer.isBuffer(b) && b.length > 1 && b[0] === 0x1f && b[1] === 0x8b;

let client = null;
let label = null;            // connection label for logs (never contains the password)
let defaultTtl = 300;
let breakerUntil = 0;
let outage = false;          // a failure happened since the last good state → epoch bump needed
let epochBumpInFlight = null;
const pendingBumps = new Set(); // farm generations that could not be bumped (retried on recovery)
const inflight = new Map();     // per-process request coalescing: key -> Promise<string|null>

const metrics = {
  started_at: new Date().toISOString(), hits: 0, misses: 0, bypass: 0, coalesced: 0, stores: 0, skipped_large: 0,
  compressed: 0, not_found_cached: 0, lock_waits: 0, errors: 0, breaker_opens: 0, bumps: 0, bump_failures: 0,
  epoch_bumps: 0, get_ms_total: 0, get_count: 0, groups: {},
};
const g = name => (metrics.groups[name] ||= { hits: 0, misses: 0, bypass: 0, coalesced: 0, stores: 0 });

function withTimeout(p, ms = OP_TIMEOUT_MS) {
  let t;
  return Promise.race([p, new Promise((_, rej) => { t = setTimeout(() => rej(new Error('redis timeout')), ms); })])
    .finally(() => clearTimeout(t));
}

function fail(err) {
  metrics.errors++;
  if (Date.now() >= breakerUntil) {
    metrics.breaker_opens++;
    console.warn(`⚠️  cache: Redis unavailable (${err && err.message}) — using PostgreSQL directly for ${BREAKER_MS / 1000}s`);
  }
  breakerUntil = Date.now() + BREAKER_MS;
  outage = true;
}

function enabled() { return !!label; }

function config(env = process.env) {
  if (String(env.REDIS_ENABLED || '').toLowerCase() !== 'true') return null;
  return {
    host: env.REDIS_HOST || '127.0.0.1',
    port: parseInt(env.REDIS_PORT, 10) || 6379,
    password: env.REDIS_PASSWORD || undefined,
    db: parseInt(env.REDIS_DB, 10) || 0,
    tls: String(env.REDIS_TLS || '').toLowerCase() === 'true',
    defaultTtl: parseInt(env.REDIS_DEFAULT_TTL, 10) || 300,
    maxConnections: Math.max(1, parseInt(env.REDIS_MAX_CONNECTIONS, 10) || 10),
  };
}

async function init(cfg = config()) {
  if (!cfg) return false;
  label = `redis${cfg.tls ? 's' : ''}://${cfg.host}:${cfg.port}/${cfg.db}`;
  defaultTtl = cfg.defaultTtl;
  const { createClient } = require('redis');
  // One shared, pipelined connection serves all requests: Redis executes commands one
  // at a time, and node-redis multiplexes concurrent requests' commands on it (connection
  // reuse, no per-request connect). REDIS_MAX_CONNECTIONS sizes the isolation pool that
  // node-redis uses only for isolated/blocking commands.
  client = createClient({
    socket: { host: cfg.host, port: cfg.port, tls: cfg.tls, connectTimeout: 1000, reconnectStrategy: n => Math.min(250 * (n + 1), 5000) },
    password: cfg.password,
    database: cfg.db,
    disableOfflineQueue: true, // never queue commands while disconnected
    isolationPoolOptions: { min: 0, max: cfg.maxConnections },
  });
  client.on('error', e => fail(e));
  client.on('end', () => { outage = true; });
  client.on('reconnecting', () => { outage = true; });
  try { await withTimeout(client.connect(), 2000); }
  catch (e) { fail(e); } // keeps reconnecting in the background; fail() marks the outage
  // No epoch bump at a normal start: a server that was not running wrote nothing.
  // Outages while running (and writes that could not reach Redis) do bump it.
  if (client.isReady) console.log(`🧠 cache: Redis connected (${label})`);
  return true;
}

// Usable now? After an outage (or at start) the epoch is bumped first, once.
async function usable() {
  if (!client || !client.isReady || Date.now() < breakerUntil) return false;
  if (outage) {
    if (!epochBumpInFlight) {
      epochBumpInFlight = (async () => {
        try {
          await initCounter(EPOCH_KEY);
          await withTimeout(client.incr(EPOCH_KEY));
          metrics.epoch_bumps++;
          for (const s of [...pendingBumps]) { await withTimeout(client.incr(genKey(s))); pendingBumps.delete(s); }
          outage = false;
        } catch (e) { fail(e); }
        finally { epochBumpInFlight = null; }
      })();
    }
    await epochBumpInFlight;
    return !outage;
  }
  return true;
}

// Timestamp-based start (ms × 1000): a re-created counter is always larger than any
// value an evicted one could have reached.
async function initCounter(key) {
  await withTimeout(client.set(key, String(Date.now() * 1000), { NX: true }));
}

// Epoch and generation in ONE round trip (MGET); created on first use.
async function counters(scope) {
  const [e, gv] = await withTimeout(client.mGet([EPOCH_KEY, genKey(scope)]));
  if (e !== null && gv !== null) return { epoch: e, gen: gv };
  if (e === null) await initCounter(EPOCH_KEY);
  if (gv === null) await initCounter(genKey(scope));
  const [e2, g2] = await withTimeout(client.mGet([EPOCH_KEY, genKey(scope)]));
  return { epoch: e2, gen: g2 };
}

// Called after a COMMIT that wrote farm data (tenantDb), or after a super admin write.
// One INCR invalidates everything cached for that scope (all records, lists, summaries).
async function bump(scope) {
  if (!enabled()) return;
  metrics.bumps++;
  try {
    if (!client || !client.isReady) throw new Error('not connected');
    await withTimeout(client.incr(genKey(scope)));
  } catch (e) {
    metrics.bump_failures++;
    pendingBumps.add(scope); // retried before the cache is used again
    fail(e);
  }
}

function normalizedQuery(q) {
  const keys = Object.keys(q || {}).filter(k => q[k] !== undefined && q[k] !== '').sort();
  return keys.map(k => `${k}=${Array.isArray(q[k]) ? q[k].map(String).join(',') : String(q[k])}`).join('&');
}

// TTL ± 10 %: entries written together do not all expire together.
const jitter = ttl => Math.max(1, Math.round(ttl * (0.9 + Math.random() * 0.2)));

function gzip(buf) { return new Promise((res, rej) => zlib.gzip(buf, { level: 6 }, (e, out) => (e ? rej(e) : res(out)))); }
function gunzip(buf) { return new Promise((res, rej) => zlib.gunzip(buf, (e, out) => (e ? rej(e) : res(out)))); }

async function encode(str) {
  const buf = Buffer.from(str);
  if (buf.length < COMPRESS_MIN) return str;
  const z = await gzip(buf);
  if (z.length < buf.length * 0.9) { metrics.compressed++; return z; }
  return str;
}
async function decode(v) {
  if (v === null || v === undefined) return null;
  if (isGzip(v)) return (await gunzip(v)).toString();
  return Buffer.isBuffer(v) ? v.toString() : v;
}
async function readKey(key) {
  return decode(await withTimeout(client.get(client.commandOptions({ returnBuffers: true }), key)));
}

function sendCached(res, val, tag) {
  res.set('X-Cache', tag);
  if (val.startsWith(NOT_FOUND_PREFIX)) return res.status(404).type('application/json').send(val.slice(NOT_FOUND_PREFIX.length));
  return res.type('application/json').send(val);
}

// Express middleware (runs AFTER verifyToken, so authorization is never skipped).
// options:
//   group        metrics group name
//   ttl          seconds (default REDIS_DEFAULT_TTL); ±10 % jitter
//   scope        'tenant' (default, key scoped to the token's farm) | 'global' (super admin)
//   when(req)    cache only matching requests (e.g. counts, not full lists)
//   lock         cross-instance lock for expensive reports (stampede protection)
//   notFoundTtl  seconds to cache a 404 of a single-record lookup (penetration protection)
function cacheRoute({ group, ttl, scope = 'tenant', when, lock = false, notFoundTtl = 0 }) {
  return async function cacheMiddleware(req, res, next) {
    const gm = g(group);
    const bypass = () => { metrics.bypass++; gm.bypass++; res.set('X-Cache', 'BYPASS'); next(); };
    if (!enabled() || req.method !== 'GET' || (when && !when(req))) return bypass();
    const s = scope === 'global' ? 'global' : req.schema_name;
    if (!s || !/^[A-Za-z0-9_]+$/.test(String(s))) return bypass();
    let key;
    try {
      if (!(await usable())) return bypass();
      const t0 = process.hrtime.bigint();
      const { epoch, gen } = await counters(s);
      const qh = crypto.createHash('sha1').update(normalizedQuery(req.query)).digest('hex').slice(0, 16);
      key = scope === 'global' ? `${P}:${epoch}:g:${gen}:${req.path}:${qh}` : `${P}:${epoch}:t:${s}:${gen}:${req.path}:${qh}`;
      const hit = await readKey(key);
      metrics.get_ms_total += Number(process.hrtime.bigint() - t0) / 1e6; metrics.get_count++;
      if (hit !== null) { metrics.hits++; gm.hits++; return sendCached(res, hit, 'HIT'); }
    } catch (e) { fail(e); return bypass(); }

    // Same key already being computed in this process → share its result (coalescing)
    if (inflight.has(key)) {
      const shared = await inflight.get(key).catch(() => null);
      if (shared !== null) { metrics.coalesced++; gm.coalesced++; return sendCached(res, shared, 'COALESCED'); }
    }
    // Expensive reports: one instance computes, the others briefly wait for its result
    if (lock) {
      try {
        const got = await withTimeout(client.set(`${key}:lock`, '1', { NX: true, PX: 5000 }));
        if (got === null) {
          metrics.lock_waits++;
          for (let i = 0; i < 10; i++) {
            await new Promise(r => setTimeout(r, 100));
            const v = await readKey(key);
            if (v !== null) { metrics.hits++; gm.hits++; return sendCached(res, v, 'HIT'); }
          }
        }
      } catch (e) { fail(e); }
    }

    metrics.misses++; gm.misses++;
    res.set('X-Cache', 'MISS');
    let resolveShared;
    const shared = new Promise(r => { resolveShared = r; });
    inflight.set(key, shared);
    const done = (val) => { if (inflight.get(key) === shared) inflight.delete(key); resolveShared(val); };
    const store = (val, seconds) => {
      encode(val)
        .then(v => withTimeout(client.set(key, v, { EX: jitter(seconds) }), 500))
        .then(() => { metrics.stores++; gm.stores++; })
        .catch(fail)
        .finally(() => { if (lock) client.del(`${key}:lock`).catch(() => {}); });
    };
    const origJson = res.json.bind(res);
    res.json = (body) => {
      let str;
      try { str = JSON.stringify(body); } catch (_) { str = undefined; }
      const ok = typeof str === 'string';
      if (ok && res.statusCode === 200 && Buffer.byteLength(str) <= MAX_BYTES) {
        done(str);
        store(str, ttl || defaultTtl);
      } else if (ok && res.statusCode === 404 && notFoundTtl > 0) {
        metrics.not_found_cached++;
        done(NOT_FOUND_PREFIX + str);
        store(NOT_FOUND_PREFIX + str, notFoundTtl);
      } else {
        if (ok && res.statusCode === 200) metrics.skipped_large++;
        done(null);
      }
      return origJson(body);
    };
    res.on('close', () => done(null)); // handler failed / client gone: waiters compute themselves
    next();
  };
}

async function stats() {
  const out = {
    enabled: enabled(), connection: label, connected: !!(client && client.isReady), breaker_open: Date.now() < breakerUntil,
    outage_pending: outage, pending_bumps: pendingBumps.size, ...metrics,
    hit_rate: (metrics.hits + metrics.misses) ? +(metrics.hits / (metrics.hits + metrics.misses)).toFixed(3) : null,
    avg_get_ms: metrics.get_count ? +(metrics.get_ms_total / metrics.get_count).toFixed(3) : null,
  };
  if (out.connected) {
    try {
      const info = await withTimeout(client.info(), 500);
      const pick = k => (info.match(new RegExp(`^${k}:(.*)$`, 'm')) || [])[1]?.trim();
      out.redis = {
        version: pick('redis_version'), used_memory: +pick('used_memory'), used_memory_human: pick('used_memory_human'),
        maxmemory_human: pick('maxmemory_human'), maxmemory_policy: pick('maxmemory_policy'),
        evicted_keys: +pick('evicted_keys'), expired_keys: +pick('expired_keys'),
        keyspace_hits: +pick('keyspace_hits'), keyspace_misses: +pick('keyspace_misses'),
        keys: +((info.match(/^db\d+:keys=(\d+)/m) || [])[1] || 0),
      };
    } catch (_) { out.redis = null; }
  }
  return out;
}

async function close() { try { if (client) await client.quit(); } catch (_) {} }

module.exports = { init, config, enabled, cacheRoute, bump, stats, close, normalizedQuery, jitter, _metrics: metrics };
