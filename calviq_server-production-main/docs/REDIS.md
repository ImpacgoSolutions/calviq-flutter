# Redis caching: architecture, operations and deployment

Redis is an **optional performance layer** for the Calviq API. PostgreSQL stays the only source of truth.

- **Off by default.** Caching runs only when `REDIS_ENABLED=true`.
- **Same responses either way.** With Redis off, unreachable or slow, every request goes to PostgreSQL and returns exactly what it would without a cache.
- **Writes never wait on Redis.** A Redis error can't make a request fail.
- **Only reads are cached.** Redis holds copies of selected `GET` responses, nothing else. No tokens, passwords or login data are ever cached.

Measured results are in [benchmarks/redis-local.md](benchmarks/redis-local.md); a summary is in [section 7](#7-benchmark-local).

---

## 1. Architecture

| Piece | File | Role |
|---|---|---|
| Cache service | `utils/cache.js` | Connection, cache keys, read-from-cache logic (`cacheRoute`), clearing a farm's cache (`bump`), compression, protection against many identical requests at once (stampedes), circuit breaker, metrics |
| Automatic invalidation | `utils/tenantDb.js` (hooks `onWriteStart`, `onCommitWrite`, wired in `server.js`) | Every request's database connection notices the first `INSERT` / `UPDATE` / `DELETE` and clears that farm's cache |
| Platform invalidation | `server.js` (middleware on `/api/admins`, `/api/super-admin`, `/api/public`, `/api/settings/platform`) | Any successful non-GET request there clears the global cache |
| Manual invalidation | `scripts/cache-invalidate.js` | For data changed outside the API (manual SQL, restores, migrations) |
| Monitoring | `GET /api/super-admin/cache-stats`, `GET /api/super-admin/metrics` | Hit/miss counters per group, Redis memory, keys, evictions, breaker state |
| Tests | `test/cache.unit.test.js`, `test/tenantdb.unit.test.js`, `test/cache.api.test.js` | See [section 6](#6-testing) |
| Benchmark | `test/cacheBenchmark.js` (`npm run bench:cache`) | Redis off vs on, at 1,000 / 10,000 / 1,00,000 cows |

### Request flow

1. `verifyToken` (or `verifySuperAdminToken`) runs first, so the cache never skips authentication.
2. `cacheRoute` builds the key from the farm (taken from the verified token, never from the client), the path and a hash of the query.
3. **HIT:** the stored JSON is returned with `X-Cache: HIT`.
4. **MISS:** the normal handler runs against PostgreSQL. A `200` response under 1 MB is stored with a TTL varied by ±10%. The response carries `X-Cache: MISS`.
5. **BYPASS:** Redis is off or down, or the request isn't cacheable. The handler runs as usual, with `X-Cache: BYPASS`.

### Keys

```
calviq:v1:{epoch}:t:{schema}:{gen}:{path}:{queryHash}    farm data
calviq:v1:{epoch}:g:{gen}:{path}:{queryHash}             super admin (global)
calviq:v1:gen:{schema}  /  calviq:v1:gen:global          generation counters
calviq:v1:epoch                                          global epoch counter
```

- **`schema`**: the farm schema from the verified JWT. It's checked against `^[A-Za-z0-9_]+$`, so one farm can never read another farm's entries.
- **`queryHash`**: SHA-1 of the query string after sorting the parameters and dropping empty ones. `?a=1&b=2` and `?b=2&a=1&c=` give the same key.
- **`gen`**: the farm's generation counter. Increasing it makes every older key of that farm unreachable at once.
- **`epoch`**: a global counter, increased when Redis comes back after an outage (see [section 3](#3-cache-invalidation)).
- Counters start from a time-based value (milliseconds × 1000). A counter that Redis evicts and recreates can't go back to an older value, so evicted counters never make old entries readable again.

---

## 2. What is cached

Only data that is read often and costs real database work: dashboards, counts, lookup data, reports and paged lists.

| Group | TTL | Endpoints |
|---|---|---|
| `dashboard` | 60 s | `/api/cows/count`, `/api/milk/today`, `/api/dashboard/summary`, `/api/blocks/stats`, `/api/alerts/pending`, `/api/treatments/withdrawal-active` (only `?limit=1`), `/api/inventory` (only `?low_stock=true`), `/api/tasks/today` and `/api/tasks/overdue` (only `?limit=1`) |
| `milk` | 60 s | `/api/milk/weekly-summary`, `/api/milk/herd-summary`, `/api/milk/yield-vs-cost`, `/api/feed/cost-per-litre` |
| `reference` | 10 min | `/api/blocks`, `/api/blocks/types`, `/api/farm-settings`, `/api/milk/quality-thresholds` |
| `lists` | 2 min | `/api/cows` and `/api/calves`, only paged requests (with `?limit=`) |
| `records` | 2 min (404s: 30 s) | `/api/cows/:id`, `/api/calves/:id` |
| `reports` (with lock) | 5 min | `/api/reports/health`, `/api/reports/health/summary`, `/api/reports/milk`, `/api/reports/animals`, `/api/reports/feed`, `/api/reports/reproduction`, `/api/nutritionist/summary`, `/api/finance/summary`, `/api/finance/kpi`, `/api/finance/cost-per-cow`, `/api/finance/custom-report` |
| `super-admin` (global) | 5 min | `/api/super-admin/analytics` |

TTLs are a safety net only. Freshness comes from invalidation (section 3), not from waiting for a TTL to run out.

**Never cached, on purpose:**

- every write (`POST`, `PUT`, `PATCH`, `DELETE`);
- login and auth;
- unpaged full lists;
- notifications;
- exports;
- anything that isn't a `200` response (apart from 404s of single records, cached for 30 s);
- responses over 1 MB.

To cache another endpoint, add `cache.cacheRoute({ group, ttl })` after `verifyToken`. Its writes are already covered by automatic invalidation.

---

## 3. Cache invalidation

**Mechanism: one counter per farm (generation-based invalidation).** Each farm has one generation counter in Redis. When that farm's data changes, a single `INCR` increases it, and every older key of the farm becomes unreachable at once. Old keys simply expire through their TTL.

- No `SCAN`, `KEYS`, `FLUSHDB` or `FLUSHALL` is ever used.
- Invalidating a farm costs one Redis command, however many entries it has cached.

**Covered automatically:**

| Operation | What happens |
|---|---|
| **Create / update / delete** | `utils/tenantDb.js` sees the first write statement of the request. **Before** it runs, the generation is increased (`onWriteStart`), and that increase finishes first. **After** `COMMIT`, it's increased again (`onCommitWrite`). |
| **Bulk operations** | A bulk request writes in one transaction, so it causes the same two increases. The cost doesn't depend on how many rows change. |
| **Rolled-back or failed transaction** | No increase after commit. The increase before the write only causes one extra cache miss and never serves wrong data. |
| **Cron jobs** | They write through the same `getClientDb`, so they invalidate the same way. |
| **Platform / super-admin writes** | Any successful non-GET request under `/api/admins`, `/api/super-admin`, `/api/public` or `/api/settings/platform` increases `gen:global`. |
| **Manual SQL, restores, data fixes** | Run `node scripts/cache-invalidate.js --env=<env> <farm_schema>`, or `--global`, or `--all`. |

**Why two increases.** Many handlers send their response before `release()` commits.

- The increase **before** the write means the app's very next request misses the cache and reads PostgreSQL, the same as with no cache at all.
- The increase **after** commit throws away anything that was cached between the write and the commit.
- **Measured cost:** reads in the first second or so after a write go to the database, then caching resumes.

**Concurrent updates can't bring back stale data.** A request reads the generation **before** it queries PostgreSQL.

- If a write commits while a slow read is still running, that read stores its result under the **old** generation.
- Nobody reads the old generation again, so a stale value can't be served afterwards.
- Unit tests 10 and 11 cover this.

**Redis outages.** If a write can't increase the farm's generation because Redis is down:

- the farm is remembered in `pendingBumps`, and every Redis failure is marked as an outage;
- before the cache is used again, the API increases the global **epoch**, which retires every entry from before the outage, then retries the pending increases;
- a cache that was unreachable during a write is therefore never trusted afterwards.

**Known gap.** If an API process **crashes** during a Redis outage, its pending increases are lost, though new processes still increase the epoch on their own outages. After an incident like that, run `node scripts/cache-invalidate.js --all`.

---

## 4. Performance and safety features

| Feature | Behaviour |
|---|---|
| Fail fast | 2 s connect timeout, 150 ms per command, no per-request retries, no offline queue |
| Circuit breaker | After any Redis error, Redis is skipped for 30 s with no added latency, then retried automatically |
| Reconnect | Background reconnects with backoff (250 ms up to 5 s) |
| Connection reuse | One shared connection per API process. node-redis pipelines all concurrent commands on it. `REDIS_MAX_CONNECTIONS` limits the extra connections node-redis opens for blocking commands. |
| Stampede protection | Identical misses inside one process share a single database query. Report endpoints (`lock: true`) also take a short Redis lock (`SET NX PX 5000`), so other API instances wait up to 1 s for the first result instead of all running the report. |
| TTL jitter | ±10% on every entry, so entries written together don't expire together |
| Cache-penetration guard | A 404 from a single-record lookup is cached for 30 s (`notFoundTtl`) |
| Compression | Payloads of 16 KB or more are gzipped, kept only when that saves at least 10% |
| Payload cap | Responses over 1 MB are never cached |
| Fewer round trips | The epoch and generation are read in one `MGET` |
| Serialization | Stored as the exact JSON bytes the handler produced, so a HIT is byte-identical to the original response |

---

## 5. Configuration

All settings come from the environment, in `.env` or `.env.<APP_ENV>`. Never commit real values: `.env*` files are git-ignored.

| Variable | Default | Meaning |
|---|---|---|
| `REDIS_ENABLED` | `false` | Must be `true` to turn caching on. Anything else means off. |
| `REDIS_HOST` / `REDIS_PORT` | `127.0.0.1` / `6379` | Redis server |
| `REDIS_PASSWORD` | (none) | Password (`requirepass`) |
| `REDIS_DB` | `0` | Database number. Use a separate number when several apps share one Redis. |
| `REDIS_TLS` | `false` | `true` for managed Redis over TLS (`rediss://`) |
| `REDIS_DEFAULT_TTL` | `300` | TTL in seconds for endpoints that don't set one |
| `REDIS_MAX_CONNECTIONS` | `10` | Limit on node-redis's extra pool for blocking commands |

> `REDIS_URL` is **not** supported. Use the separate `REDIS_*` settings above.

### Local development (Windows)

1. Install a Redis server.
   - Memurai (Redis-compatible Windows service) or Redis under WSL both work.
   - **Memurai Developer Edition is not allowed in production and stops after 10 days.** Restart the "Memurai" service when that happens.
2. In `.env.test`, set:
   ```
   REDIS_ENABLED=true
   REDIS_HOST=127.0.0.1
   REDIS_PORT=6379
   REDIS_PASSWORD=<the requirepass value from memurai.conf / redis.conf>
   ```
3. Run `npm run start:test`.
   - The startup log should show `🧠 cache: Redis connected (redis://127.0.0.1:6379/0)`.
   - `⚠️ cache: Redis unavailable (...)` means the API is using PostgreSQL directly. Most often that's a wrong password (`WRONGPASS`), or Redis not running (`ECONNREFUSED`).
4. Check that it works: call any cached endpoint twice. The first response has `X-Cache: MISS`, the second `X-Cache: HIT`.

**Troubleshooting `WRONGPASS` with Memurai.** The service may be running with a password that differs from `memurai.conf`, for example after a `CONFIG SET` that was never saved with `CONFIG REWRITE`. Restart the Memurai service from an admin prompt (`Restart-Service Memurai`) so it loads the password from the file.

---

## 6. Testing

| Command | Needs | Covers |
|---|---|---|
| `npm run test:cache:local` | Local PostgreSQL + local Redis (`.env.bench`). Nothing shared, no real logins. | The 9 **live API tests** (`test/cache.api.test.js`), against two throwaway local farms and a local super admin, on a server it starts itself |
| `npm run test:cache` | Local Redis. The API part also needs `CALVIQ_USER`/`CALVIQ_PASS` and `CALVIQ_USER2`/`CALVIQ_PASS2` (two farms on the shared test DB; farm B gets +1 trial day) and `REDIS_ENABLED=true` in `.env.test`; without these, those tests are skipped. | Unit tests and the live API tests on the shared test DB |
| `node --test test/cache.unit.test.js test/tenantdb.unit.test.js` | Local Redis only | The 21 unit tests below |
| `node --test test/milkSummary.local.test.js` | `.env.bench` + farm `cacheapi_a` (created by `test:cache:local`) | Milk summary trigger correctness ([REPORT_QUERY_OPTIMIZATION.md §6](REPORT_QUERY_OPTIMIZATION.md#6-monthly-distinct-cow-summary)) |
| `npm run bench:cache` | Local PostgreSQL + local Redis (`.env.bench`) | Performance, [section 7](#7-benchmark-local) |

**Live API tests** (`npm run test:cache:local`): 9 of 9 passed on 2 runs on 27 Nov 2026. They cover:

- miss → hit with an identical body;
- a new milk entry visible immediately;
- create, update and delete of tasks never returning stale counts;
- a bulk vaccination insert invalidating, and a failed (rolled-back) bulk write not invalidating;
- two farms isolated from each other;
- record cache;
- only paged lists cached;
- the super-admin global cache, retired by a platform write, and unreadable with a farm token;
- the stats endpoint working for super admins only.

**Unit tests:** 21 of 21 passed on 27 Nov 2026 against local Redis. They cover:

- miss then hit, with identical bytes;
- query normalization;
- farm isolation;
- invalidating one farm only, with no SCAN or FLUSH;
- TTL expiry with jitter;
- gzip round-trip;
- 404 caching, and that 500 is never cached;
- `when` filters;
- 20 concurrent misses running only one query (stampede);
- only a **committed** write invalidating;
- invalidation finishing **before** the write runs;
- Redis unreachable: requests bypass the cache with no errors;
- tenantDb connection-lifetime safety.

**Manual checks on the shared test DB (27 Nov 2026):**

- Repeated reads: `MISS` (84–154 ms), then `HIT` (4–7 ms).
- Create block: the next read was `MISS` with the new block.
- Delete block: the next read was `MISS` without it.
- Caching resumed about 2 s after the write.

---

## 7. Benchmark (local)

Run `npm run bench:cache`. It needs a local PostgreSQL database named `*bench*` or `*test*` and a local Redis, configured in `.env.bench`. The script refuses to use non-local hosts.

For each size (1,000 / 10,000 / 1,00,000 cows) it:

1. creates an isolated farm `farm_cachebench<N>` through the normal admin-provisioning trigger;
2. seeds N cows, 7 days of milk per cow, N/10 treatments and 20 blocks;
3. starts the real API twice, with Redis off and then on;
4. sends 50 concurrent clients at 9 cached endpoints.

Full results: [benchmarks/redis-local.md](benchmarks/redis-local.md). Raw data: `benchmarks/redis-local.json`.

### Results (27 Nov 2026)

All 9 endpoints, 50 concurrent clients, 500 requests per endpoint, measured on one Windows laptop:

These results include the report-query optimization ([REPORT_QUERY_OPTIMIZATION.md](REPORT_QUERY_OPTIMIZATION.md)). The run from before that change is kept in `benchmarks/redis-local.before-query-optimization.md`.

| Cows (milk rows) | Mode | P50 ms | P95 ms | P99 ms | req/s | DB statements | DB rows read |
|---|---|---:|---:|---:|---:|---:|---:|
| 1,000 (7,000) | Redis off | 87.5 | 559 | 845 | 354 | 10,020 | 57 lakh |
| | Redis on | 65.1 | 107 | 117 | 721 | 14 | 19,502 |
| 10,000 (70,000) | Redis off | 85.5 | 446 | 615 | 376 | 10,020 | 3.3 crore |
| | Redis on | 61.3 | 110 | 124 | 743 | 14 | 58,740 |
| 1,00,000 (7,00,000) | Redis off | 96.4 | 1,058 | 1,121 | 196 | 10,029 | 30.5 crore |
| | Redis on | 71.8 | 109 | 118 | 678 | 14 | 5,80,625 |

**Steady state.** With a warm cache:

- P95 stays around 107–110 ms at every data size; without Redis it's 0.45–1.1 s.
- Throughput is 2.0× higher at 1,000 cows and 3.5× higher at 1,00,000.
- PostgreSQL runs about 700× fewer statements and reads 290–560× fewer rows.
- Hit ratio was 0.998 (9 misses, one per endpoint, then all hits).
- The cache used about 42–103 KB of Redis memory per farm.

**Without Redis, the reports themselves are now fast enough too.** At 1,00,000 cows, before the query optimization, Redis-off P95 was 10 s and 410 of 500 milk-report requests failed. Now P95 is 1.06 s, the milk report alone takes about 60 ms, and nothing fails under load. The heaviest remaining endpoint under load is the animals report, at about 1 s. See [REPORT_QUERY_OPTIMIZATION.md](REPORT_QUERY_OPTIMIZATION.md#5-under-load-benchmark).

**What these numbers don't show:**

- **No writes during the run.** In real use every write clears the farm's cache (section 3), so the hit ratio will be lower and some requests will still pay the full PostgreSQL cost.
- **About 65 ms is the API's own limit, not Redis.** A single cached request takes 4–7 ms. At 50 concurrent clients, one Node process (JWT check, per-request console logging, JSON) becomes the bottleneck. More API instances, or less per-request logging, would lower it further.
- **Database CPU wasn't measured.** It needs admin rights on Windows; rows read and buffer accesses stand in for it.

---

## 8. Monitoring

**API metrics.** Both endpoints need a super-admin token.

- `GET /api/super-admin/cache-stats` returns:
  - `enabled`, `connected`, `breaker_open`, `outage_pending`, `pending_bumps`;
  - `hits`, `misses`, `hit_rate`, `bypass`, `coalesced`, `stores`, `compressed`, `skipped_large`, `not_found_cached`, `lock_waits`;
  - `errors`, `breaker_opens`, `bumps`, `bump_failures`, `epoch_bumps`, `avg_get_ms`;
  - per-group counters;
  - Redis `version`, `used_memory`, `maxmemory`, `maxmemory_policy`, `evicted_keys`, `expired_keys`, `keyspace_hits` / `keyspace_misses`, `keys`.
- `GET /api/super-admin/metrics` returns the same `cache` block together with API latency per route, database statements, pool and host metrics.

All counters are **per API process, since it started**.

**Redis itself.** Use `memurai-cli` or `redis-cli`, with `-a <password>`:

- `INFO memory`: `used_memory_human`, `maxmemory_human`, `mem_fragmentation_ratio`
- `INFO stats`: `keyspace_hits`, `keyspace_misses`, `evicted_keys`, `expired_keys`
- `SLOWLOG GET 10` and `--latency`
- `--scan --pattern "calviq:v1:*" | head`, for inspection only. Never use `KEYS` in production.

**Suggested alerts:**

| Signal | Meaning |
|---|---|
| `connected: false` or `breaker_open: true` for more than a few minutes | Redis unreachable. The API is still fine, but there's no caching. |
| `errors` or `bump_failures` rising | A flaky Redis connection |
| `hit_rate` below 0.5 under steady traffic | TTLs too short, or writes too frequent |
| `evicted_keys` rising | Increase `maxmemory` |
| `skipped_large` rising | Responses over 1 MB. Consider paging that endpoint. |

---

## 9. Production deployment

> **Not done.** Nothing in production was changed. Every step below needs explicit approval.
>
> The full checklist for this release, covering the password change, the now-required `DB_*` settings, Redis, and the database changes at startup, is [PRODUCTION_DEPLOYMENT.md](PRODUCTION_DEPLOYMENT.md). Its section 2 has the Redis steps below.

1. **Provision Redis.**
   - Use a managed Redis (for example AWS ElastiCache, Upstash or Redis Cloud) or a dedicated Linux Redis 7+, in the same region and network as the API.
   - Require a password, and TLS where offered.
   - Set `maxmemory` (about 256 MB is plenty to start) with `maxmemory-policy allkeys-lru`. Every Calviq entry has a TTL.
   - Persistence isn't needed, since the cache can always be rebuilt.
   - **Don't** use Memurai Developer Edition.
   - Sharing a Redis with StockLyte is fine: the key prefixes (`calviq:` vs `stocklyte:`) never collide. Still give Calviq its own `REDIS_DB`, for example `1`.
2. **Set environment variables** on the production host, in its environment or secret store, never in git:
   ```
   REDIS_ENABLED=false          # first deploy: off
   REDIS_HOST=<host>
   REDIS_PORT=6379
   REDIS_PASSWORD=<secret>
   REDIS_DB=1
   REDIS_TLS=true               # if managed / TLS
   ```
3. **Deploy with `REDIS_ENABLED=false`** and check that nothing changed. No database migration is needed for caching.
4. **Turn it on:** set `REDIS_ENABLED=true` and restart. Then verify:
   - the log shows `🧠 cache: Redis connected`;
   - `GET /api/super-admin/cache-stats` shows `connected: true`;
   - repeated dashboard loads return `X-Cache: HIT`;
   - after editing a cow or block, the next load is `MISS` with the new value.
5. **Rollback:** set `REDIS_ENABLED=false` and restart. Responses are identical without Redis.
6. **Several API instances:** all of them must use the same Redis and `REDIS_DB`, so invalidations reach every instance.
7. **After manual SQL in production**, run `node scripts/cache-invalidate.js <farm_schema>` (or `--all`).

---

## 10. Known limitations

- **No `REDIS_URL`.** Connect with the separate `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` / `REDIS_TLS` settings.
- **Whole-farm invalidation.** Any write clears that farm's entire cache, not just related groups. That's simpler and can't miss a dependency, but farms with very frequent writes get lower hit rates.
- **Writes outside the API** (manual SQL, other services) aren't seen. Run `scripts/cache-invalidate.js` afterwards.
- **Request coalescing is per process.** Across instances, only the report endpoints (`lock: true`) are protected.
- **Single Redis node** (or primary with replicas). Redis Cluster isn't supported.
- **Writes aren't cached on save.** A record is cached on its next read, not when it's created; the spec listed this as optional.
