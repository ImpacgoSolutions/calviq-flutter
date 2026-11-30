# Redis cache benchmark (local)

Measured 2026-11-27 10:03 UTC by `npm run bench:cache` (test/cacheBenchmark.js). All values are measured, none estimated.

**Machine:**

- 13th Gen Intel(R) Core(TM) i7-13620H, 16 logical cores, 16 GB RAM, Windows.
- Node v22.18.0, PostgreSQL 18.1 on x86_64-windows, memurai_version:4.1.2 (Memurai, Redis-compatible), all on the same machine.
- One API process (`node server.js --env=bench`), PostgreSQL pool of 15 connections.

**Load:**

- 9 cached endpoints, 500 requests each, 50 concurrent clients, measured one endpoint after another.
- Before each run, every endpoint is called 3 times to warm up PostgreSQL and, in the Redis-on run, the cache.
- The Redis-on run starts with an empty cache for that farm.

**Data per farm:**

- N cows, 7 days of milk entries per cow (7 × N rows).
- N / 10 treatments and 20 blocks.
- Cow `created_at` spread over about 5 years; every 10th cow has an insurance expiry date within 2 years.

**How each value is measured:**

- **Latency and throughput** are measured by the client and include HTTP and JSON handling.
- **DB statements** are counted by the API itself (`utils/metrics.js`).
- **Rows read** and **buffer accesses** come from `pg_stat_database` (tup_returned + tup_fetched, blks_hit + blks_read).
- **API CPU** is the CPU time of the API process.

> **Database CPU was not measured.** PostgreSQL runs as a Windows service under another account, and reading its CPU needs admin rights. Rows read and buffer accesses measure the database work instead.

## Summary

| Cows | Mode | P50 ms | P95 ms | P99 ms | Throughput req/s | DB statements | DB rows read | DB buffer accesses | API CPU s | Hit ratio |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1,000 | Redis off | 87.5 | 559.2 | 845.3 | 353.9 | 10,020 | 56,54,516 | 2,06,347 | 15.4 | – |
| 1,000 | Redis on | 65.1 | 107.1 | 116.8 | 720.9 | 14 | 19,502 | 5,919 | 8.4 | 0.998 |
| | **Improvement** | **1.3×** | **5.2×** | **7.2×** | **2.0×** | **715.7× fewer** | **289.9× fewer** | | | |
| 10,000 | Redis off | 85.5 | 445.5 | 614.8 | 376 | 10,020 | 3,27,10,573 | 23,72,474 | 14.3 | – |
| 10,000 | Redis on | 61.3 | 109.8 | 123.7 | 742.8 | 14 | 58,740 | 7,374 | 8.7 | 0.998 |
| | **Improvement** | **1.4×** | **4.1×** | **5.0×** | **2.0×** | **715.7× fewer** | **556.9× fewer** | | | |
| 1,00,000 | Redis off | 96.4 | 1058.2 | 1120.6 | 196.4 | 10,029 | 30,54,04,207 | 28,53,125 | 19.8 | – |
| 1,00,000 | Redis on | 71.8 | 108.6 | 118.2 | 678.2 | 14 | 5,80,625 | 36,561 | 9.5 | 0.998 |
| | **Improvement** | **1.3×** | **9.7×** | **9.5×** | **3.5×** | **716.4× fewer** | **526.0× fewer** | | | |

## Per endpoint: P50 / P95 / P99 latency in ms

### 1,000 cows (7,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 90.8 / 135.2 / 159.2 | 65 / 106 / 115.8 | 531.7 | 742.9 | 0 / 0 | HIT 500 |
| `/cows/count` | 76.7 / 92.1 / 114.8 | 60.5 / 82.5 / 85.5 | 646.4 | 789.4 | 0 / 0 | HIT 500 |
| `/milk/today` | 72.4 / 87.7 / 92.4 | 59.1 / 67.1 / 67.6 | 678.4 | 833.2 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 83.8 / 103.9 / 113.9 | 67.1 / 77.4 / 87.3 | 572.2 | 741.7 | 0 / 0 | HIT 500 |
| `/blocks` | 75.9 / 101.6 / 104.2 | 65.1 / 95.4 / 99.3 | 617.5 | 729.7 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 113.7 / 153.3 / 158.8 | 74.8 / 84.2 / 88.9 | 410.4 | 667.4 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 541 / 999.9 / 1135.7 | 104.4 / 120.4 / 127.5 | 90.4 | 474.5 | 0 / 0 | HIT 500 |
| `/reports/animals` | 113.5 / 133.9 / 162.1 | 63.9 / 74.3 / 79.7 | 438.5 | 782 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 69.1 / 78.8 / 98.1 | 52.1 / 67.3 / 68 | 724.7 | 941.9 | 0 / 0 | HIT 500 |

### 10,000 cows (70,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 84.9 / 122.1 / 153.2 | 57.4 / 85.5 / 94.1 | 571.5 | 824.2 | 0 / 0 | HIT 500 |
| `/cows/count` | 78.5 / 92.2 / 105 | 54.7 / 58.2 / 58.5 | 635.5 | 905.3 | 0 / 0 | HIT 500 |
| `/milk/today` | 78.2 / 88.3 / 93.3 | 54.6 / 58.9 / 59.7 | 643.3 | 909 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 83.5 / 110.7 / 120.6 | 64.3 / 71.2 / 76.6 | 571 | 770.1 | 0 / 0 | HIT 500 |
| `/blocks` | 80.6 / 107.7 / 112.1 | 66.1 / 79.9 / 90.9 | 572.2 | 763 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 112.9 / 149 / 154.6 | 74.4 / 86.7 / 94.3 | 409.8 | 673 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 431.7 / 634.8 / 659.4 | 108 / 131.1 / 134.8 | 112.4 | 465.4 | 0 / 0 | HIT 500 |
| `/reports/animals` | 135.5 / 161.5 / 172.8 | 68.6 / 89.3 / 90 | 358.5 | 730.5 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 71.3 / 80.4 / 99.3 | 52.6 / 64.9 / 76.4 | 700.4 | 925.8 | 0 / 0 | HIT 500 |

### 1,00,000 cows (7,00,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 92.3 / 124.5 / 164.9 | 62.4 / 88.1 / 98.1 | 513.8 | 761.5 | 0 / 0 | HIT 500 |
| `/cows/count` | 86.6 / 112.6 / 130.3 | 60.2 / 74.5 / 76.5 | 576.8 | 810.5 | 0 / 0 | HIT 500 |
| `/milk/today` | 75.3 / 89 / 93.6 | 69.2 / 77.8 / 78.8 | 656.8 | 728.8 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 247.5 / 380.4 / 391.3 | 86.3 / 93.2 / 94.6 | 204.6 | 606.4 | 0 / 0 | HIT 500 |
| `/blocks` | 78.8 / 103.3 / 128 | 72.7 / 89.4 / 91.1 | 584.5 | 678.6 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 262.3 / 329.7 / 345.7 | 74.8 / 91.4 / 93.7 | 205.6 | 662.9 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 335.5 / 433.8 / 446.2 | 107.8 / 119.8 / 127.7 | 148.3 | 470.7 | 0 / 0 | HIT 500 |
| `/reports/animals` | 1052.6 / 1136.6 / 1194.6 | 78.8 / 91.5 / 93 | 47.9 | 643.5 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 70.9 / 105.7 / 129.9 | 51.3 / 65.7 / 66.5 | 654.8 | 964.5 | 0 / 0 | HIT 500 |

## Redis

| Cows | Hits | Misses | Hit ratio | Coalesced misses | Stored entries | Compressed | Cache keys | Cache memory |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1,000 | 4518 | 9 | 0.998 | 0 | 9 | 2 | 16 | 41.6 KB |
| 10,000 | 4518 | 9 | 0.998 | 0 | 9 | 3 | 25 | 75.6 KB |
| 1,00,000 | 4518 | 9 | 0.998 | 0 | 9 | 3 | 30 | 102.5 KB |

- **Cache keys** and **Cache memory** cover the keys that match `calviq:v1:*` in the benchmark's Redis database (`REDIS_DB` in `.env.bench`), summed with `MEMORY USAGE`.
- The hit/miss counters cover the whole Redis-on run, including the warm-up requests.
