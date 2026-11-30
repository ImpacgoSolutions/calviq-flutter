# Redis cache benchmark (local)

Measured 2026-11-27 09:01 UTC by `npm run bench:cache` (test/cacheBenchmark.js). All values are measured, none estimated.

**Machine:**

- 13th Gen Intel(R) Core(TM) i7-13620H, 16 logical cores, 16 GB RAM, Windows.
- Node v22.18.0, PostgreSQL 18.1 on x86_64-windows, memurai_version:4.1.2 (Memurai, Redis-compatible), all on the same machine.
- One API process (`node server.js --env=bench`), PostgreSQL pool of 15 connections.

**Load:**

- 9 cached endpoints, 300 requests each, 50 concurrent clients, measured one endpoint after another.
- Before each run, every endpoint is called 3 times to warm up PostgreSQL and, in the Redis-on run, the cache.
- The Redis-on run starts with an empty cache for that farm.

**Data per farm:**

- N cows, 7 days of milk entries per cow (7 × N rows).
- N / 10 treatments and 20 blocks.

**How each value is measured:**

- **Latency and throughput** are measured by the client and include HTTP and JSON handling.
- **DB statements** are counted by the API itself (`utils/metrics.js`).
- **Rows read** and **buffer accesses** come from `pg_stat_database` (tup_returned + tup_fetched, blks_hit + blks_read).
- **API CPU** is the CPU time of the API process.

> **Database CPU was not measured.** PostgreSQL runs as a Windows service under another account, and reading its CPU needs admin rights. Rows read and buffer accesses measure the database work instead.

## Summary

| Cows | Mode | P50 ms | P95 ms | P99 ms | Throughput req/s | DB statements | DB rows read | DB buffer accesses | API CPU s | Hit ratio |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1,000 | Redis off | 92.9 | 923 | 988.3 | 268.1 | 9,023 | 1,22,98,688 | 31,87,843 | 16.6 | – |
| 1,000 | Redis on | 65.4 | 109.7 | 118.8 | 712.9 | 14 | 27,153 | 8,923 | 9 | 0.998 |
| | **Improvement** | **1.4×** | **8.4×** | **8.3×** | **2.7×** | **644.5× fewer** | **452.9× fewer** | | | |
| 10,000 | Redis off | 96.6 | 8382.6 | 9400.8 | 45 | 9,039 | 11,04,03,719 | 2,57,89,256 | 22.9 | – |
| 10,000 | Redis on | 65.2 | 105.2 | 131.7 | 719.6 | 14 | 61,670 | 10,739 | 8.7 | 0.998 |
| | **Improvement** | **1.5×** | **79.7×** | **71.4×** | **16.0×** | **645.6× fewer** | **1790.2× fewer** | | | |
| 1,00,000 | Redis off | 123.4 | 10028.9 | 35474.6 | 15.1 | 7,425 | 67,24,72,946 | 15,83,33,820 | 25.2 | – |
| 1,00,000 | Redis on | 68.2 | 119 | 141.7 | 675.3 | 14 | 4,87,927 | 61,724 | 9.7 | 0.998 |
| | **Improvement** | **1.8×** | **84.3×** | **250.4×** | **44.7×** | **530.4× fewer** | **1378.2× fewer** | | | |

**Failed requests:**

- **1,00,000 cows, Redis off:** `/reports/milk?filter=month` returned 410 of 500 responses with a non-200 status, under 50 concurrent clients.

## Per endpoint: P50 / P95 / P99 latency in ms

### 1,000 cows (7,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 91.5 / 144 / 178.4 | 64.2 / 88.5 / 91 | 518.7 | 763.6 | 0 / 0 | HIT 500 |
| `/cows/count` | 91.4 / 116.9 / 123.6 | 60.9 / 73.6 / 80.4 | 533.7 | 818.7 | 0 / 0 | HIT 500 |
| `/milk/today` | 78.8 / 96.5 / 124 | 58.2 / 73.2 / 81.4 | 618.6 | 839.2 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 86.1 / 116.6 / 144.7 | 74.2 / 84.4 / 85.9 | 548.3 | 689.7 | 0 / 0 | HIT 500 |
| `/blocks` | 81.5 / 109.3 / 112.9 | 66.5 / 84.2 / 93.8 | 576.3 | 735.1 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 115.5 / 152 / 155.7 | 77.3 / 105.2 / 107.8 | 405.8 | 635.5 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 916.2 / 1004 / 1022.7 | 109.1 / 120.6 / 125.8 | 55.1 | 464.1 | 0 / 0 | HIT 500 |
| `/reports/animals` | 130.4 / 152.1 / 161.3 | 63.6 / 84.9 / 86.8 | 388.1 | 780 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 70.2 / 78 / 97.9 | 52 / 66.1 / 70.3 | 718.7 | 929 | 0 / 0 | HIT 500 |

### 10,000 cows (70,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 90.2 / 135.7 / 166.9 | 60.5 / 92.2 / 114.1 | 534.7 | 766.1 | 0 / 0 | HIT 500 |
| `/cows/count` | 84.7 / 101.5 / 125.2 | 62.3 / 78.1 / 79.7 | 583.4 | 785.1 | 0 / 0 | HIT 500 |
| `/milk/today` | 86.3 / 109.2 / 122.4 | 57.9 / 67.2 / 68.3 | 574.6 | 836.5 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 327.2 / 395.3 / 406.7 | 67.2 / 85.1 / 86.2 | 185.8 | 734.5 | 0 / 0 | HIT 500 |
| `/blocks` | 80.4 / 108.2 / 126.7 | 65.7 / 77.5 / 93.9 | 571.7 | 755.1 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 112.9 / 149 / 157.4 | 74.8 / 84.2 / 94.4 | 412.4 | 662.2 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 8281.4 / 9511.6 / 9709 | 101.4 / 135.9 / 144 | 5.9 | 473.5 | 0 / 0 | HIT 500 |
| `/reports/animals` | 754.7 / 837.6 / 926.3 | 69.6 / 76.4 / 78.1 | 66.5 | 745.2 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 75.4 / 122.4 / 148.7 | 54 / 63.9 / 68 | 637 | 928.4 | 0 / 0 | HIT 500 |

### 1,00,000 cows (7,00,000 milk rows)

| Endpoint | Redis off P50 / P95 / P99 | Redis on P50 / P95 / P99 | Off req/s | On req/s | Non-200 off / on | X-Cache on |
|---|---|---|---:|---:|---:|---|
| `/dashboard/summary` | 112.8 / 249.5 / 299.1 | 65.4 / 89.9 / 96.6 | 373.2 | 742.3 | 0 / 0 | HIT 500 |
| `/cows/count` | 105.5 / 140.7 / 173.1 | 59.2 / 79.6 / 84.8 | 423.1 | 824 | 0 / 0 | HIT 500 |
| `/milk/today` | 79.2 / 118.6 / 143 | 55.4 / 75.5 / 85.4 | 607.7 | 836 | 0 / 0 | HIT 500 |
| `/blocks/stats` | 3208.7 / 3921.1 / 4180.7 | 69.5 / 77.1 / 79.7 | 15.1 | 727.5 | 0 / 0 | HIT 500 |
| `/blocks` | 93.1 / 121.3 / 146.5 | 66.5 / 78.5 / 81.6 | 512.2 | 744.5 | 0 / 0 | HIT 500 |
| `/cows?page=1&limit=50` | 751.5 / 843.7 / 880.3 | 79.5 / 123.9 / 128.7 | 68.1 | 570.7 | 0 / 0 | HIT 500 |
| `/reports/milk?filter=month` | 10018.2 / 36374.9 / 36893.8 | 112.9 / 145.2 / 150.6 | 3 | 442.5 | 410 / 0 | HIT 500 |
| `/reports/animals` | 8209.4 / 10426.8 / 10888.4 | 70.8 / 118.9 / 120.8 | 5.8 | 653.4 | 0 / 0 | HIT 500 |
| `/reports/health/summary` | 81.5 / 137.2 / 189.9 | 61.4 / 95.9 / 108.1 | 566.7 | 766.4 | 0 / 0 | HIT 500 |

## Redis

| Cows | Hits | Misses | Hit ratio | Coalesced misses | Stored entries | Compressed | Cache keys | Cache memory |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1,000 | 4518 | 9 | 0.998 | 0 | 9 | 2 | 12 | 48.8 KB |
| 10,000 | 4518 | 9 | 0.998 | 0 | 9 | 2 | 17 | 81.6 KB |
| 1,00,000 | 4518 | 9 | 0.998 | 0 | 9 | 2 | 15 | 53.1 KB |

- **Cache keys** and **Cache memory** cover the keys that match `calviq:v1:*` in the benchmark's Redis database (`REDIS_DB` in `.env.bench`), summed with `MEMORY USAGE`.
- The hit/miss counters cover the whole Redis-on run, including the warm-up requests.
