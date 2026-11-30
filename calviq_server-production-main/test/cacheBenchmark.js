'use strict';
// Redis cache benchmark — BEFORE (Redis off) vs AFTER (Redis on). LOCAL ONLY.
//
//   npm run bench:cache                (uses .env.bench)
//
// Optional: BENCH_SIZES=1000,10000,100000  BENCH_CONCURRENCY=50
//           BENCH_REQUESTS=300   (requests per endpoint per mode)
//           BENCH_PORT=3100      BENCH_OUT=docs/benchmarks/redis-local.md
//
// For every dataset size it creates (once) an isolated farm "cachebench<N>" through the
// normal admin-provisioning trigger, seeds N cows (+ 7 days of milk per cow, N/10
// treatments, 20 blocks), then starts the REAL API (node server.js --env=bench) twice —
// REDIS_ENABLED=false and =true — and fires concurrent requests at cached endpoints.
//
// Measured (never estimated):
//   • client latency P50 / P95 / P99 and throughput per endpoint and overall
//   • PostgreSQL statements executed by the API (utils/metrics.js counter)
//   • PostgreSQL rows read + buffer accesses (pg_stat_database deltas)
//   • API process CPU seconds
//   • Redis hit ratio, keys and memory of the cache database (REDIS_DB)
//
// SAFETY: refuses to run unless DB_HOST and REDIS_HOST are localhost and DB_NAME
// contains "bench" or "test". Creates / reseeds only farm_cachebench* schemas.
const { spawn, execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..');
require('dotenv').config({ path: path.join(ROOT, '.env.bench'), quiet: true });
const { Pool } = require('pg');
const jwt = require('jsonwebtoken');
const { createClient } = require('redis');

const E = process.env;
const LOCAL = ['127.0.0.1', 'localhost', '::1'];
if (!LOCAL.includes(E.DB_HOST) || !/bench|test/i.test(E.DB_NAME || '')) { console.error('Refusing: DB must be local and named *bench* / *test* (.env.bench)'); process.exit(2); }
if (!LOCAL.includes(E.REDIS_HOST || '127.0.0.1')) { console.error('Refusing: Redis must be local'); process.exit(2); }

const SIZES = (E.BENCH_SIZES || '1000,10000,100000').split(',').map(Number);
const CONC = Number(E.BENCH_CONCURRENCY) || 50;
const REQS = Number(E.BENCH_REQUESTS) || 300;
const PORT = Number(E.BENCH_PORT) || 3100;
const OUT = path.join(ROOT, E.BENCH_OUT || 'docs/benchmarks/redis-local.md');
const API = `http://127.0.0.1:${PORT}/api`;

const ENDPOINTS = [
  ['Dashboard summary', '/dashboard/summary'],
  ['Cow count', '/cows/count'],
  ['Milk today', '/milk/today'],
  ['Block stats', '/blocks/stats'],
  ['Blocks (lookup)', '/blocks'],
  ['Cows list (page 1, 50)', '/cows?page=1&limit=50'],
  ['Milk report (month)', '/reports/milk?filter=month'],
  ['Animals report', '/reports/animals'],
  ['Health summary report', '/reports/health/summary'],
];

const pool = new Pool({ host: E.DB_HOST, port: +E.DB_PORT, database: E.DB_NAME, user: E.DB_USER, password: E.DB_PASSWORD, ssl: false, max: 4 });
const q = (sql, p) => pool.query(sql, p).then(r => r.rows);
const sleep = ms => new Promise(r => setTimeout(r, ms));
const pct = (a, p) => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.ceil((p / 100) * s.length) - 1)]; };
const r1 = x => (x === null || x === undefined ? null : Math.round(x * 10) / 10);

// ── dataset ────────────────────────────────────────────────────────────────
async function ensureFarm(n) {
  const name = `cachebench${n}`;
  let [a] = await q(`SELECT id, schema_name FROM public.admins WHERE username = $1`, [name]);
  if (!a) {
    [a] = await q(`INSERT INTO public.admins (first_name, last_name, username, email, password_hash, organization_name, plan_type)
                   VALUES ($1, 'bench', $1, $2, 'x-not-a-login', 'Cache benchmark', 'trial')
                   RETURNING id, schema_name`, [name, `${name}@bench.local`]);
  }
  return { adminId: a.id, schema: a.schema_name };
}

async function seed({ adminId, schema }, n) {
  const S = `"${schema}"`;
  const [{ c }] = await q(`SELECT COUNT(*)::int c FROM ${S}.cows`);
  const [{ m }] = await q(`SELECT COUNT(*)::int m FROM ${S}.milk_production_entries`);
  if (c === n && m === n * 7) return false;
  const t0 = Date.now();
  const cl = await pool.connect();
  try {
    await cl.query('BEGIN');
    await cl.query(`TRUNCATE ${S}.treatments, ${S}.milk_production_entries, ${S}.cows, ${S}.blocks CASCADE`);
    await cl.query(`INSERT INTO ${S}.blocks (block_name, block_type, capacity, admin_id, is_active)
                    SELECT 'Block ' || g, (ARRAY['General','Lactating','Dry','Calf'])[1 + g % 4], 50 + g * 10, $1, true
                    FROM generate_series(1, 20) g`, [adminId]);
    // created_at spread over ~5 years (a farm does not register its whole herd this month);
    // every 10th cow has an insurance expiry within the next 2 years.
    await cl.query(`INSERT INTO ${S}.cows (tag_number, breed, age, lactation_count, status, block_id, birth_date, is_active, admin_id,
                                          created_at, insurance_expiry_date)
                    SELECT 'BENCH-' || lpad(g::text, 6, '0'),
                           (ARRAY['HF','Jersey','Gir','Sahiwal'])[1 + g % 4], 2 + g % 8, g % 6,
                           (ARRAY['Lactating','Pregnant','Dry','Sick','Open'])[1 + g % 5],
                           (SELECT id FROM ${S}.blocks ORDER BY block_name OFFSET (g % 20) LIMIT 1),
                           CURRENT_DATE - ((2 + g % 8) * 365), true, $1,
                           now() - make_interval(days => (g * 7919) % 1825),
                           CASE WHEN g % 10 = 0 THEN CURRENT_DATE + (g * 31) % 730 END
                    FROM generate_series(1, $2) g`, [adminId, n]);
    // total_milk is a generated column
    await cl.query(`INSERT INTO ${S}.milk_production_entries (cow_id, entry_date, morning_milk, evening_milk, admin_id)
                    SELECT c.id, CURRENT_DATE - d, 6 + (random() * 6)::numeric(5,2), 5 + (random() * 5)::numeric(5,2), $1
                    FROM ${S}.cows c CROSS JOIN generate_series(0, 6) d`, [adminId]);
    await cl.query(`INSERT INTO ${S}.treatments (cow_id, cow_tag, treatment_type, medication_name, diagnosis, treatment_date,
                                                withdrawal_days, withdrawal_ends_at, is_active, admin_id)
                    SELECT c.id, c.tag_number, 'Antibiotic', 'Bench med', 'Bench diagnosis', CURRENT_DATE - (r % 20)::int,
                           7, CURRENT_DATE + ((r % 10)::int - 3), true, $1
                    FROM (SELECT id, tag_number, row_number() OVER () r FROM ${S}.cows) c WHERE c.r % 10 = 0`, [adminId]);
    await cl.query('COMMIT');
  } catch (e) { await cl.query('ROLLBACK'); throw e; } finally { cl.release(); }
  await q(`ANALYZE ${S}.cows`); await q(`ANALYZE ${S}.milk_production_entries`); await q(`ANALYZE ${S}.treatments`);
  console.log(`  seeded ${schema}: ${n} cows, ${n * 7} milk entries, ${n / 10} treatments in ${((Date.now() - t0) / 1000).toFixed(1)} s`);
  return true;
}

// ── API process ─────────────────────────────────────────────────────────────
// Refuse when something already listens on the port: on Windows a second server can start on
// the same port without an error, and requests would silently go to the old process.
function portFree(port) {
  return new Promise(res => {
    const s = require('net').connect({ host: '127.0.0.1', port }, () => { s.destroy(); res(false); });
    s.on('error', () => res(true));
  });
}
async function assertPortFree(port) {
  if (!(await portFree(port))) throw new Error(`port ${port} is already in use by another process: stop it (or set BENCH_PORT) and run again`);
}

function startApi(redis, schema) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, ['server.js', '--env=bench'], {
      cwd: ROOT, env: { ...process.env, APP_ENV: 'bench', PORT: String(PORT), REDIS_ENABLED: redis ? 'true' : 'false' },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let buf = '', listening = false, migrated = false, provisioned = false, done = false;
    const onData = d => {
      if (done) return; // keep draining, ignore (the API logs every request)
      buf += d.toString();
      if (/Server is running on port/.test(buf)) listening = true;
      if (/All migrations completed/.test(buf)) migrated = true;
      if (buf.includes(`Schema provisioned: ${schema}`)) provisioned = true; // partitioning / summary backfill done
      if (redis && /Redis unavailable/.test(buf)) { done = true; reject(new Error('Redis unavailable for the AFTER run')); }
      if (listening && migrated && provisioned) { done = true; setTimeout(() => resolve(child), 1500); }
      if (buf.length > 200000) buf = buf.slice(-20000);
    };
    child.stdout.on('data', onData); child.stderr.on('data', onData);
    child.on('exit', code => { if (!done) { done = true; reject(new Error(`API exited (${code}):\n${buf.slice(-3000)}`)); } });
    setTimeout(() => { if (!done) { done = true; child.kill(); reject(new Error('API start timeout:\n' + buf.slice(-3000))); } }, 600000);
  });
}
const stopApi = child => new Promise(r => { child.once('exit', r); child.kill(); setTimeout(r, 5000); });

function cpuSeconds(pid) {
  try {
    return Number(execFileSync('powershell', ['-NoProfile', '-Command', `(Get-Process -Id ${pid}).TotalProcessorTime.TotalSeconds`], { encoding: 'utf8' }).trim().replace(',', '.'));
  } catch (_) {
    try { // Linux / macOS
      const t = fs.readFileSync(`/proc/${pid}/stat`, 'utf8').split(') ')[1].split(' ');
      return (Number(t[11]) + Number(t[12])) / 100;
    } catch (__) { return null; }
  }
}

async function pgStats() {
  await q('SELECT pg_stat_clear_snapshot()');
  const [r] = await q(`SELECT tup_returned::bigint, tup_fetched::bigint, blks_hit::bigint, blks_read::bigint, xact_commit::bigint
                       FROM pg_stat_database WHERE datname = current_database()`);
  return Object.fromEntries(Object.entries(r).map(([k, v]) => [k, Number(v)]));
}

async function apiMetrics(superTok) {
  const r = await fetch(`${API}/super-admin/metrics`, { headers: { Authorization: `Bearer ${superTok}` } });
  const j = await r.json();
  return j.data;
}

// ── load ────────────────────────────────────────────────────────────────────
async function load(pathname, tok, total, conc) {
  const lat = []; let i = 0, errors = 0; const tags = {};
  const t0 = performance.now();
  await Promise.all(Array.from({ length: conc }, async () => {
    while (i < total) {
      i++;
      const s = performance.now();
      try {
        const r = await fetch(API + pathname, { headers: { Authorization: `Bearer ${tok}` } });
        await r.arrayBuffer();
        if (r.status !== 200) errors++;
        const x = r.headers.get('x-cache') || 'none'; tags[x] = (tags[x] || 0) + 1;
      } catch (_) { errors++; }
      lat.push(performance.now() - s);
    }
  }));
  const secs = (performance.now() - t0) / 1000;
  return { n: lat.length, errors, tags, p50: r1(pct(lat, 50)), p95: r1(pct(lat, 95)), p99: r1(pct(lat, 99)), rps: r1(lat.length / secs), secs, lat };
}

async function redisCacheFootprint(rc) {
  let keys = 0, bytes = 0;
  for await (const batch of rc.scanIterator({ MATCH: 'calviq:v1:*', COUNT: 1000 })) { // benchmark-only (local)
    for (const k of (Array.isArray(batch) ? batch : [batch])) { keys++; bytes += Number(await rc.memoryUsage(k)) || 0; }
  }
  return { keys, bytes };
}

async function runMode(farm, redis, tok, superTok) {
  await assertPortFree(PORT);
  const child = await startApi(redis, farm.schema);
  try {
    // warm-up: one request per endpoint (fills PostgreSQL buffers; on AFTER also the cache)
    for (const [, p] of ENDPOINTS) await load(p, tok, 3, 1);
    const m0 = await apiMetrics(superTok); const pg0 = await pgStats(); const cpu0 = cpuSeconds(child.pid);
    const per = []; const all = [];
    const t0 = performance.now();
    for (const [label, p] of ENDPOINTS) {
      const r = await load(p, tok, REQS, CONC);
      per.push({ label, path: p, ...r, lat: undefined }); all.push(...r.lat);
      if (r.errors) console.log(`    ! ${label}: ${r.errors} non-200 responses`);
    }
    const secs = (performance.now() - t0) / 1000;
    await sleep(1200); // pg_stat_database is flushed asynchronously
    const m1 = await apiMetrics(superTok); const pg1 = await pgStats(); const cpu1 = cpuSeconds(child.pid);
    return {
      per,
      overall: { n: all.length, p50: r1(pct(all, 50)), p95: r1(pct(all, 95)), p99: r1(pct(all, 99)), rps: r1(all.length / secs) },
      db: {
        statements: m1.db.statements - m0.db.statements,
        rows_read: (pg1.tup_returned - pg0.tup_returned) + (pg1.tup_fetched - pg0.tup_fetched),
        buffer_accesses: (pg1.blks_hit - pg0.blks_hit) + (pg1.blks_read - pg0.blks_read),
        disk_reads: pg1.blks_read - pg0.blks_read,
      },
      api_cpu_s: cpu0 !== null && cpu1 !== null ? r1(cpu1 - cpu0) : null,
      cache: m1.cache,
    };
  } finally { await stopApi(child); }
}

if (process.argv.includes('--report-only')) { // rebuild the .md from the saved .json
  const j = JSON.parse(fs.readFileSync(OUT.replace(/.md$/, '.json'), 'utf8'));
  fs.writeFileSync(OUT, report(j.env, j.results)); console.log('Report rebuilt: ' + path.relative(ROOT, OUT)); process.exit(0);
}

(async () => {
  const rc = createClient({ socket: { host: E.REDIS_HOST, port: +E.REDIS_PORT }, password: E.REDIS_PASSWORD || undefined, database: +E.REDIS_DB || 0 });
  rc.on('error', () => {});
  await rc.connect();
  const [ver] = await q('SELECT version() v'); const info = await rc.info('server');
  const env = {
    when: new Date().toISOString(), node: process.version, pg: ver.v.split(',')[0],
    redis: (info.match(/^(memurai_version|redis_version):(.*)$/m) || [])[0]?.trim(),
    cpu: require('os').cpus()[0].model.trim(), cores: require('os').cpus().length, ram_gb: Math.round(require('os').totalmem() / 2 ** 30),
  };
  console.log(`Benchmark: sizes ${SIZES.join(', ')} · ${REQS} req/endpoint · concurrency ${CONC} · ${ENDPOINTS.length} endpoints`);
  const results = [];
  for (const n of SIZES) {
    console.log(`\n▶ ${n.toLocaleString('en-IN')} cows`);
    const farm = await ensureFarm(n);
    const reseeded = await seed(farm, n);
    if (reseeded) await rc.incr(`calviq:v1:gen:${farm.schema}`); // data changed outside the API (same as scripts/cache-invalidate.js)
    const tok = jwt.sign({ userId: farm.adminId, role: 'admin', admin_id: farm.adminId, schema_name: farm.schema }, E.JWT_SECRET_KEY, { expiresIn: '2h' });
    const superTok = jwt.sign({ super_admin_id: 'bench', role: 'super_admin' }, E.JWT_SECRET_KEY, { expiresIn: '2h' });
    console.log('  BEFORE (Redis off)…');
    const before = await runMode(farm, false, tok, superTok);
    console.log(`    P50 ${before.overall.p50} ms · P95 ${before.overall.p95} · P99 ${before.overall.p99} · ${before.overall.rps} req/s · ${before.db.statements} DB statements`);
    await rc.incr(`calviq:v1:gen:${farm.schema}`); // start AFTER cold, like a fresh deploy
    const memBefore = await redisCacheFootprint(rc);
    console.log('  AFTER (Redis on)…');
    const after = await runMode(farm, true, tok, superTok);
    const memAfter = await redisCacheFootprint(rc);
    after.redis_footprint = memAfter; after.redis_footprint_before = memBefore;
    console.log(`    P50 ${after.overall.p50} ms · P95 ${after.overall.p95} · P99 ${after.overall.p99} · ${after.overall.rps} req/s · ${after.db.statements} DB statements · hit ratio ${after.cache && after.cache.hit_rate}`);
    results.push({ n, schema: farm.schema, before, after });
  }
  await rc.quit(); await pool.end();
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT.replace(/\.md$/, '.json'), JSON.stringify({ env, CONC, REQS, ENDPOINTS, results }, null, 2));
  fs.writeFileSync(OUT, report(env, results));
  console.log(`\nReport: ${path.relative(ROOT, OUT)}`);
  process.exit(0); // keep-alive HTTP sockets to the stopped API would otherwise hold the process open
})().catch(e => { console.error('BENCHMARK FAILED:', e.message); process.exit(1); });

// ── report ──────────────────────────────────────────────────────────────────
function report(env, results) {
  const x = (a, b) => (a && b ? `${(a / b).toFixed(1)}×` : '–');
  const L = [];
  L.push('# Redis cache benchmark (local)', '');
  L.push(`Measured ${env.when.slice(0, 16).replace('T', ' ')} UTC by \`npm run bench:cache\` (test/cacheBenchmark.js). All values are measured, none estimated.`, '');
  L.push('**Machine:**', '');
  L.push(`- ${env.cpu}, ${env.cores} logical cores, ${env.ram_gb} GB RAM, Windows.`);
  L.push(`- Node ${env.node}, ${env.pg}, ${env.redis} (Memurai, Redis-compatible), all on the same machine.`);
  L.push(`- One API process (\`node server.js --env=bench\`), PostgreSQL pool of 15 connections.`, '');
  L.push('**Load:**', '');
  L.push(`- ${ENDPOINTS.length} cached endpoints, ${REQS} requests each, ${CONC} concurrent clients, measured one endpoint after another.`);
  L.push('- Before each run, every endpoint is called 3 times to warm up PostgreSQL and, in the Redis-on run, the cache.');
  L.push('- The Redis-on run starts with an empty cache for that farm.', '');
  L.push('**Data per farm:**', '');
  L.push('- N cows, 7 days of milk entries per cow (7 × N rows).');
  L.push('- N / 10 treatments and 20 blocks.');
  L.push('- Cow `created_at` spread over about 5 years; every 10th cow has an insurance expiry date within 2 years.', '');
  L.push('**How each value is measured:**', '');
  L.push('- **Latency and throughput** are measured by the client and include HTTP and JSON handling.');
  L.push('- **DB statements** are counted by the API itself (`utils/metrics.js`).');
  L.push('- **Rows read** and **buffer accesses** come from `pg_stat_database` (tup_returned + tup_fetched, blks_hit + blks_read).');
  L.push('- **API CPU** is the CPU time of the API process.', '');
  L.push('> **Database CPU was not measured.** PostgreSQL runs as a Windows service under another account, and reading its CPU needs admin rights. Rows read and buffer accesses measure the database work instead.', '');
  L.push('## Summary', '');
  L.push('| Cows | Mode | P50 ms | P95 ms | P99 ms | Throughput req/s | DB statements | DB rows read | DB buffer accesses | API CPU s | Hit ratio |');
  L.push('|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|');
  for (const r of results) {
    for (const [mode, d] of [['Redis off', r.before], ['Redis on', r.after]]) {
      L.push(`| ${r.n.toLocaleString('en-IN')} | ${mode} | ${d.overall.p50} | ${d.overall.p95} | ${d.overall.p99} | ${d.overall.rps} | ${d.db.statements.toLocaleString('en-IN')} | ${d.db.rows_read.toLocaleString('en-IN')} | ${d.db.buffer_accesses.toLocaleString('en-IN')} | ${d.api_cpu_s ?? '–'} | ${mode === 'Redis on' ? (d.cache?.hit_rate ?? '–') : '–'} |`);
    }
    L.push(`| | **Improvement** | **${x(r.before.overall.p50, r.after.overall.p50)}** | **${x(r.before.overall.p95, r.after.overall.p95)}** | **${x(r.before.overall.p99, r.after.overall.p99)}** | **${x(r.after.overall.rps, r.before.overall.rps)}** | **${x(r.before.db.statements, r.after.db.statements)} fewer** | **${x(r.before.db.rows_read, r.after.db.rows_read)} fewer** | | | |`);
  }
  const failing = [];
  for (const r of results) for (const [mode, d] of [['Redis off', r.before], ['Redis on', r.after]]) for (const p of d.per) if (p.errors) failing.push(`- **${r.n.toLocaleString('en-IN')} cows, ${mode}:** \`${p.path}\` returned ${p.errors} of ${p.n} responses with a non-200 status, under ${CONC} concurrent clients.`);
  if (failing.length) L.push('', '**Failed requests:**', '', ...failing);
  L.push('', '## Per endpoint: P50 / P95 / P99 latency in ms', '');
  for (const r of results) {
    L.push(`### ${r.n.toLocaleString('en-IN')} cows (${(r.n * 7).toLocaleString('en-IN')} milk rows)`, '');
    L.push('| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |');
    L.push('|---|---|---|---:|---:|---:|---|');
    r.before.per.forEach((b, i) => {
      const a = r.after.per[i];
      L.push(`| \`${b.path}\` | ${b.p50} / ${b.p95} / ${b.p99} | ${a.p50} / ${a.p95} / ${a.p99} | ${b.rps} | ${a.rps} | ${b.errors} / ${a.errors} | ${Object.entries(a.tags).map(([k, v]) => `${k} ${v}`).join(', ')} |`);
    });
    L.push('');
  }
  L.push('## Redis', '');
  L.push('| Cows | Hits | Misses | Hit ratio | Coalesced misses | Stored entries | Compressed | Cache keys | Cache memory |');
  L.push('|---:|---:|---:|---:|---:|---:|---:|---:|---:|');
  for (const r of results) {
    const c = r.after.cache || {};
    L.push(`| ${r.n.toLocaleString('en-IN')} | ${c.hits} | ${c.misses} | ${c.hit_rate} | ${c.coalesced} | ${c.stores} | ${c.compressed} | ${r.after.redis_footprint.keys} | ${(r.after.redis_footprint.bytes / 1024).toFixed(1)} KB |`);
  }
  L.push('');
  L.push('- **Cache keys** and **Cache memory** cover the keys that match `calviq:v1:*` in the benchmark\'s Redis database (`REDIS_DB` in `.env.bench`), summed with `MEMORY USAGE`.');
  L.push('- The hit/miss counters cover the whole Redis-on run, including the warm-up requests.', '');
  return L.join('\n');
}
