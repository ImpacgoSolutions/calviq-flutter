# Report query optimization: milk report, animals report, block stats

**27 Nov 2026, local only.**

- **Scope:** three endpoints that slowed down or failed at large data sizes in the Redis benchmark: `GET /api/reports/milk`, `GET /api/reports/animals` and `GET /api/blocks/stats`.
- **Compatibility:** the responses, their field names and their value types are unchanged. Only the way the data is read changed.
- **Production:** not deployed, and no production database was touched.

## 1. Results

### Single request, Redis off, 1,00,000-cow farm (7,00,000 milk rows)

Measured through the API on the local benchmark database.

| Endpoint | Before | After (query rewrite) | After (+ monthly summary, §6) |
|---|---:|---:|---:|
| `/reports/milk` (month) | 5,932 ms | 267 ms | **61 ms** |
| `/reports/milk?filter=week` | 5,889 ms | 206 ms | **30 ms** |
| `/reports/milk?filter=day` | 784 ms | 30 ms | **23 ms** |
| `/reports/milk` custom, 4 days | 2,879 ms | 125 ms | 180 ms (not a whole month: semi-join) |
| `/reports/milk` custom, 10 years | 5,766 ms | 182 ms | **28 ms** |
| `/reports/animals` | 163 ms | **44 ms** |
| `/blocks/stats` | 87 ms | **22 ms** |

> In the "Before" column, the three new indexes already existed on this farm. The old queries can't use them, except the insurance query. So the real before-value of `/reports/animals` was about 70 ms higher (the insurance scan).

### The queries themselves (`EXPLAIN ANALYZE`, same farm)

| Query | Before | After | Change |
|---|---:|---:|---|
| Milk: per-cow detail rows | 699 ms | 18 ms | Reads about 1,025 rows instead of 1,00,001 |
| Milk: period totals | 617–870 ms | 0.2 ms | Read from `milk_daily_summary` |
| Milk: distinct cows in period | (part of the totals query) | 0 ms for one day or one whole month; about 230–290 ms otherwise | One day: `milk_daily_summary`. One whole month (the default report): `milk_month_summary`, see [section 6](#6-monthly-distinct-cow-summary). Otherwise: a semi-join |
| Block stats | 55–65 ms | 9 ms | Counted from an index only, no cow rows read |
| Animals: status summary | 56 ms | 13 ms | Counted from an index only |
| Animals: block distribution | 60 ms | 11 ms | Counted from an index only |
| Animals: insurance expiring | 70 ms | 2 ms | Partial index |

### Under load

50 concurrent clients, with the other cached endpoints running too. See [section 5](#5-under-load-benchmark).

## 2. What changed

### `/api/reports/milk` (`server.js`, route `GET /api/reports/milk`)

The new path runs when the farm's daily summary is active (`MILK_SUMMARY=on` and `milkSummary.ready(schema)`). Otherwise the original queries run unchanged.

1. **Detail rows** (capped at 1,000, newest first):
   - **Before:** joined *every* entry in the period to `cows`, grouped and sorted all of them, then kept 1,001.
   - **Now:** the days that have entries come from `milk_daily_summary`, newest first. For each day, cows are read in tag order through the existing index `(admin_id, tag_number)`, and each cow's entry for that day through `(cow_id, entry_date)`. Each day stops after the rows still needed.
   - **Why it's still exact:** a day yields at most as many rows as it has cows (`cow_count`), so more days are fetched only while rows are still missing.
   - **Same output:** the rows, their order (date descending, then tag) and the `detail_truncated` flag are the same as before.
2. **Totals** (`total_milk`, `total_morning`, `total_evening`):
   - Summed from `milk_daily_summary`, which the existing trigger keeps exact inside every write transaction.
   - Entries without a cow are subtracted, because the original `JOIN cows` excluded them. Normally there are none.
3. **Active cows** (distinct cows in the period):
   - If the period contains one day of entries, the summary's exact `cow_count` is used.
   - Otherwise `SELECT COUNT(*) FROM cows c WHERE EXISTS (entry of c in the period)` runs. That's the same count as the old `COUNT(DISTINCT m.cow_id)`, but without the join and the totals.
   - **Alternatives tested, under 50 concurrent requests** (1,00,000 cows, 7 days, 15 connections), in queries per second:

     | Form | Queries/s |
     |---|---:|
     | `EXISTS` (kept) | **6.9** |
     | `LATERAL … LIMIT 1` (one probe per cow) | 4.2 |
     | `COUNT(DISTINCT cow_id)` | 4.0 |

     An index-only form (filtering `cows.admin_id` instead of `m.admin_id`) took about 320 ms alone and wasn't faster either.
4. The daily chart and the forecast already used the summary; they're unchanged.

**One new assumption.** A farm's cows carry that farm's `admin_id`. The faster detail query filters `cows.admin_id`, so it can walk the tag index in order.

- I checked the shared test database (`farm_impacgo`, `farm_manisha`): 0 milk entries point to a cow with another `admin_id`, and 0 entries have no cow.

### `/api/blocks/stats`

- **Before:** `LEFT JOIN cows … GROUP BY` read every active cow's row.
- **Now:** a per-block `COUNT(*)` read only from the new partial index `idx_q_cows_block_status_active (block_id, status) WHERE is_active`. The plan shows `Heap Fetches: 0`.
- Ties on `block_name` are now ordered by `id`. Before, their order was undefined, and the test farm has two blocks both named "Milking Shed A".

### `/api/reports/animals`

- **Status summary:**
  - **Before:** seven `COUNT(*) FILTER (…)` columns over every cow.
  - **Now:** active cows grouped by `(status, has_calf)`, read only from `idx_q_cows_admin_status_active`. That's a handful of rows, totalled in JavaScript.
  - Values and JSON types are unchanged: the counts are still strings, as PostgreSQL returns `bigint`.
- **Block distribution:** per-block counts from `idx_q_cows_block_status_active`, the same index as block stats. Every count in that query is of active cows only, which is exactly what the partial index holds.
  - Blocks with equal counts are now ordered by name; before, their order was undefined.
- **Insurance expiring:** the new partial index `idx_q_cows_admin_insurance` replaces a full table scan.
  - Cows expiring on the same day are now ordered by tag; before, their order was undefined.
- The recent-additions, trend and calf queries already used indexes and are unchanged.

### New indexes

Added to the per-farm `queryIndexes` list in `server.js`, so they're created at startup like the existing ones:

| Index | Size at 1,00,000 cows | Used by |
|---|---:|---|
| `idx_q_cows_block_status_active ON cows (block_id, status) WHERE is_active` | 720 kB | block stats, animals block distribution |
| `idx_q_cows_admin_status_active ON cows (admin_id, status, has_calf) WHERE is_active` | 712 kB | animals summary |
| `idx_q_cows_admin_insurance ON cows (admin_id, insurance_expiry_date) WHERE is_active AND insurance_expiry_date IS NOT NULL` | 88 kB | insurance expiring |

- **Write cost:** small. They're partial, three narrow columns, on `cows`, which changes far less often than milk entries.
- **Production rollout:** like the other `queryIndexes`, they're created with a plain `CREATE INDEX IF NOT EXISTS` at startup.
  - A plain create briefly blocks writes to `cows` while it builds. That's milliseconds for normal herd sizes.
  - For very large production farms, create them first with `CREATE INDEX CONCURRENTLY` and the same names. The startup step then finds them already there.

## 3. How correctness was verified

**Benchmark farms.** For 27 requests (3 farms × block stats, animals with day, week and month, milk with day, week, month, a 4-day range and a 10-year range), the responses were captured from the old code and the new code and compared field by field:

- 24 were byte-identical.
- 3 animals reports differed only in the order of `insurance_expiring` rows that share an expiry date. The set of rows was identical and correctly sorted by date. That order was undefined before, and is now fixed by tag.

**Real data on the shared test database** (`farm_impacgo`), 8 requests, all fresh cache misses before and after:

- All 5 milk-report variants were identical, including a 2-year range with 89 KB of detail rows.
- Block stats and 2 animals reports had identical rows. Only the order of blocks with the same name or the same count differed, which was undefined before.

The three new indexes now exist in `farm_impacgo` and `farm_manisha` on the test database, created by the normal server startup.

## 4. Benchmark data change

The benchmark seed (`test/cacheBenchmark.js`) now creates more realistic cows:

- `created_at` is spread over 5 years. Before, every cow was created "today", which made the animals report's recent-additions and trend queries scan the whole herd.
- 10% of cows have an insurance expiry date.

The existing benchmark farms were updated the same way, so the before/after query timings in [section 1](#1-results) use the same data.

## 5. Under load (benchmark)

**How it was measured:** `npm run bench:cache` with **Redis off**, so these are the raw database paths. 50 concurrent clients, 500 requests per endpoint, while the other 6 benchmark endpoints run in the same session.

- **Before:** `benchmarks/redis-local.before-query-optimization.md`.
- **After:** `benchmarks/redis-local.md`, which includes the monthly summary.
- **Data change:** the "after" run uses the more realistic seed from [section 4](#4-benchmark-data-change).

| Cows | Endpoint | P50 ms before → after | P95 ms before → after | req/s before → after | Failed requests before → after |
|---:|---|---|---|---|---|
| 1,000 | `/reports/milk` | 916 → 541 | 1,004 → 1,000 | 55 → 90 | 0 → 0 |
| 1,000 | `/reports/animals` | 130 → 114 | 152 → 134 | 388 → 439 | 0 → 0 |
| 1,000 | `/blocks/stats` | 86 → 84 | 117 → 104 | 548 → 572 | 0 → 0 |
| 10,000 | `/reports/milk` | 8,281 → **432** | 9,512 → **635** | 5.9 → **112** | 0 → 0 |
| 10,000 | `/reports/animals` | 755 → **136** | 838 → **162** | 67 → **359** | 0 → 0 |
| 10,000 | `/blocks/stats` | 327 → **84** | 395 → **111** | 186 → **571** | 0 → 0 |
| 1,00,000 | `/reports/milk` | 10,018 → **336** | 36,375 → **434** | 3.0 → **148** | **410 → 0** |
| 1,00,000 | `/reports/animals` | 8,209 → **1,053** | 10,427 → **1,137** | 5.8 → **48** | 0 → 0 |
| 1,00,000 | `/blocks/stats` | 3,209 → **248** | 3,921 → **380** | 15 → **205** | 0 → 0 |

**All 9 endpoints together, Redis off:**

| Cows | P95 ms | Throughput | DB rows read |
|---:|---|---|---|
| 1,000 | 923 → 559 | 268 → 354 req/s | 1.23 crore → 57 lakh |
| 10,000 | 8,383 → **446** | 45 → **376** req/s | 11.0 crore → 3.3 crore |
| 1,00,000 | 10,029 → **1,058** | 15 → **196** req/s | 67.2 crore → 30.5 crore, no failed requests |

**With Redis on**, all endpoints are cache hits (P95 about 107–110 ms). The optimization matters for cache misses: the first request after any write, or after the TTL runs out.

**Still heaviest at 1,00,000 cows:** `/reports/animals`, about 1 s under this load. It's 44 ms alone; the remaining cost is reading every active cow's index entries for the counts. It's fine at 10,000 cows (136 ms).

## 6. Monthly distinct-cow summary

The exact count of distinct cows over a period was the last expensive part of the milk report (about 0.27 s alone at 1,00,000 cows, and the reason for the 410 failures under load). It's now kept, exact, in **`milk_month_summary`** (`admin_id, month, cow_count`), which is maintained together with `milk_daily_summary` in `utils/milkSummary.js`.

**When the report uses it:**

- All entry days of the period lie in one month, **and** the period contains every entry day of that month. That's checked against `milk_daily_summary`.
- That covers the default "this month" report and any week inside one month.
- Any other period uses the semi-join from [section 2](#2-what-changed).

### A counting bug fixed along the way, in the existing daily summary too

The previous trigger kept `cow_count` with a **per-row** check: "is there another entry of this cow on this day?"

- When **one statement** writes several entries of the same cow, the check fails. Deleting a cow cascades to all its milk entries in one statement, and so does a multi-row insert or update.
- Every row's check runs after the whole statement, sees the other rows already gone (or already there), and changes the count once per entry instead of once per cow.
- I reproduced it locally: deleting test entries drove the counts to −10 and −3.
- It affected `milk_daily_summary.cow_count` when a cow had several entries on one day in one statement. A month count built the same way would have been wrong on every cow deletion.

**Fix: count distinct cows once per statement.**

| Trigger | Fires | Does |
|---|---|---|
| `trg_milk_daily_summary` | per row | Locks the month row, then the day row (fixed order, no deadlocks), and maintains the day sums and `rows_n` |
| `trg_milk_summary_cows_ins/upd/del` | per statement, with transition tables | For every (cow, day) and (cow, month) the statement touched: *after* = entries now, *before* = after − inserted + deleted. 0 → >0 adds the cow, >0 → 0 removes it |

- The statement triggers run after the row triggers, so this transaction already holds the month and day locks. Concurrent writers of the same farm and month wait on them.
- The count uses a fresh READ COMMITTED snapshot, so it's exact under concurrency.

**Existing schemas** are rebuilt once, automatically, at the next start with `MILK_SUMMARY=on`. That's an exact recount from the raw table, which also corrects any wrong daily counts. Partition maintenance (`utils/partitioning/milk.js`) moves or rebuilds all four triggers.

### Tests: `test/milkSummary.local.test.js`

These run against a throwaway local farm. 5 of 5 passed, on 3 repeated runs. After every step, `verify()` compares both summary tables with a fresh recount.

- **Insert, same-month duplicate, value update, move to another month, change of cow, delete, entry without a cow:** exact.
- **10 concurrent transactions** writing, then deleting, the same cow in the same month: exact (no lost or double count).
- **Multi-day bulk write together with a single write** in the same month: no deadlock.
- **One statement writing several entries of the same cow** (insert, move, delete): exact. This failed with the per-row design.
- **Deleting a cow (ON DELETE CASCADE):** the month count drops by exactly 1.

**Where the summaries were checked:**

- All 5 local benchmark and test farms, and `farm_impacgo` / `farm_manisha` on the shared test database: `verify()` ok.
- All 15 milk-report variants on the benchmark farms and all 5 on `farm_impacgo`: identical to the original code.

### Cost

- **A single milk save, the way the app does it** (`UPDATE`, then `INSERT`): 1.2 → 2.0 ms at P50, measured over 300 saves.
- **One statement inserting 10,000 entries:** 1.6 → 3.0 s. The app doesn't save milk this way; it saves one entry per request.
- **Lock queueing:** milk writers of the same farm and month queue on that month's row until they commit. Each save holds it for a few milliseconds.

### Rollback

`node migrations/2026-11-27_milk_daily_summary.js --env=<env> --rollback` removes both summary tables, all four triggers and the functions. The endpoints fall back to their raw queries.

**Don't run an older server version against a database that has the new triggers.** An old rebuild would bring back the per-row counting next to the statement triggers, and counts would be doubled. See [PRODUCTION_DEPLOYMENT.md, section 3b](PRODUCTION_DEPLOYMENT.md#3b-milk-summary-only-with-milk_summaryon).
