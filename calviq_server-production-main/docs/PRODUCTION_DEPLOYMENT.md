# Production deployment checklist (Redis, report optimization, credentials)

> **Nothing here has been done in production.** Every step needs explicit approval and is carried out by whoever operates the production server. All changes so far were made and tested locally.

This covers four code changes made on 27 Nov 2026:

| Change | Detail |
|---|---|
| Redis response cache | [REDIS.md](REDIS.md) |
| Faster milk / animals / block-stats reports, monthly distinct-cow summary | [REPORT_QUERY_OPTIMIZATION.md](REPORT_QUERY_OPTIMIZATION.md) |
| **Hardcoded database credentials removed from `server.js`** | the server now refuses to start without `DB_*` settings |
| `.env.example` | lists every setting the server reads |
| `deploy.sh` + `GET /api/health` | one-command, self-checking deployment with automatic rollback |

---

## Quick path: deploy with `deploy.sh` (Ubuntu server)

The backend repository is `github.com/impacgodeveloper/calviq_server-production`. The server runs a git checkout of it.

### Before the first deploy

**1. Find out which database production really uses.**

The current production code (`main`, 7 Aug 2026) falls back to the **old Supabase database** whenever `DB_*` settings are missing, and the committed `.env` has none. Check the running app:

```bash
pm2 env <id> | grep DB_                                  # or: sudo systemctl show <unit> -p Environment
grep DB_ .env
```

If neither shows `DB_HOST`, production **is on Supabase**. Decide which database to use and set its `DB_*` values first.

**2. Put the settings in `.env`, using `.env.example` as the template.**

- `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_SSL`
- `JWT_SECRET_KEY`: **use a new value** (`openssl rand -hex 32`). The old one is committed in git. Everyone has to log in again once, and unsent offline saves are kept through that.
- `REDIS_ENABLED=false` for the first deploy.

**3. Make sure Node.js is version 20 or newer:** `node -v`. `geoip-lite` asks for Node 24; it ran on Node 22 in local tests, and npm only shows a warning.

### First deploy

The code currently on the server has no `deploy.sh` yet, so run a copy of it from `/tmp`:

```bash
cd /path/to/calviq_server-production
git fetch origin
git show origin/release/redis-offline-sync:deploy.sh > /tmp/deploy.sh
bash /tmp/deploy.sh --dir "$PWD" --check                         # pre-flight only, changes nothing
bash /tmp/deploy.sh --dir "$PWD" release/redis-offline-sync      # deploy
```

### Later deploys

```bash
./deploy.sh            # latest commit of the current branch
./deploy.sh main       # or a named branch
```

### What `deploy.sh` does

1. **Checks before touching anything:**
   - Node 18 or newer, npm, git and curl are installed;
   - it finds the app in pm2 by its folder (or uses `PM2_APP` / `SYSTEMD_SERVICE`);
   - all `DB_*` settings and `JWT_SECRET_KEY` are set, in `.env` or the app's pm2 or systemd environment;
   - there are no uncommitted code changes on the server.
2. **Backs up** `.env`, `firebase-service-account.json` and the current commit, and moves the running `node_modules` aside, to `.deploy-backup/<time>/`.

   This matters because, from this release on, `.env`, the Firebase key and `node_modules` are no longer tracked. A plain `git pull` would delete them from the server.
3. **Updates the code** (fetch + checkout), then **puts the secrets back**.
4. **Installs packages** with `npm ci --omit=dev` and checks the syntax.
5. **Restarts the app**, then waits up to 90 seconds for `GET /api/health` to return `{"ok":true,"db":true,…}`.
6. **If anything fails, rolls back automatically:** the previous commit, the exact previous `node_modules` (including packages installed by hand, such as `nodemailer` and `geoip-lite`, which the old `package.json` never listed), the secrets, and a restart.
7. **If it's interrupted** (Ctrl+C, closed SSH session or an error), it still restores `.env` and the Firebase key, and prints how to go back by hand.

It keeps the 3 most recent backups.

### After it succeeds

Watch `pm2 logs` for a while. Then turn on Redis as described in [section 2](#2-redis): set `REDIS_ENABLED=true`, run `./deploy.sh` again, and check `curl -s localhost:3000/api/health`, which should show `"redis":true`.

---

## 0. Old credentials in git (no action needed)

The repository `ImpacgoSolutions/calviq-flutter` (commit `cc66c37`, `server.js` and `server.js.backup`) contains the user, host and password of the **former Supabase database**.

- **Status:** Calviq no longer uses Supabase (confirmed 27 Nov 2026), so these credentials don't open anything in use.
- **Already done:** the working copy is cleaned.
- **Optional:** make sure that Supabase project is deleted or paused, so the old password really opens nothing.
- **Current database:** its credentials (the AWS RDS host seen in an older backup, `server.js.bak`) were **never committed**. I checked the pushed commit: neither the RDS host nor its password is in it.
- **Rule from now on:** never put credentials into code. The server now refuses to start without them in the environment (section 1).

---

## 1. Before deploying the new `server.js`: set the database variables

The new code has **no fallback credentials**: the old fallback pointed at the former Supabase database.

- **Check first:** the local copy of the production `.env` contains only `JWT_SECRET_KEY`, `JWT_EXPIRES_IN` and `PORT`. Confirm on the production server where its `DB_*` values actually come from: its real `.env`, or the host's environment.
- **If they're missing there,** the new code **refuses to start**, and logs:

  ```
  ❌ [production] missing DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD in .env / environment — refusing to start
  ```

On the production host, set the following for the **current** database, using `.env.example` as the template:

```
DB_HOST=<current production database host>
DB_PORT=5432
DB_NAME=<database name>
DB_USER=<user>
DB_PASSWORD=<password>
DB_SSL=true
```

`DB_SSL=false` is only for a server without SSL.

Keep the SMTP settings and `FIREBASE_SERVICE_ACCOUNT` as they are today.

---

## 2. Redis

**Provision:**

- Use a managed Redis (AWS ElastiCache, Upstash or Redis Cloud) or a Linux Redis 7+ server, in the same region as the API.
- Require a password, and use TLS if offered.
- Set `maxmemory` to 256 MB with `maxmemory-policy allkeys-lru`.
- Persistence isn't needed.
- **Don't use Memurai Developer Edition.** It isn't licensed for production and stops after 10 days.
- Sharing StockLyte's Redis is fine (the key prefixes differ). Give Calviq its own database number.

**Settings,** first deploy with Redis off:

```
REDIS_ENABLED=false
REDIS_HOST=<redis host>
REDIS_PORT=6379
REDIS_PASSWORD=<redis password>
REDIS_DB=1
REDIS_TLS=true
REDIS_DEFAULT_TTL=300
REDIS_MAX_CONNECTIONS=10
```

> Calviq doesn't read `REDIS_URL`. If StockLyte is configured with `REDIS_URL=rediss://:<password>@<host>:<port>/<db>`, copy its parts into the separate settings above.

**Turn it on:**

1. Set `REDIS_ENABLED=true` and restart.
2. Verify, in this order:
   - the log shows `🧠 cache: Redis connected (rediss://<host>:6379/1)`;
   - `GET /api/super-admin/cache-stats` (super-admin token) shows `connected: true`;
   - the second load of the dashboard returns the header `X-Cache: HIT`;
   - after editing a cow or block, the next load is `X-Cache: MISS` and shows the new value.

**Rollback:** set `REDIS_ENABLED=false` and restart. Responses are identical without Redis.

---

## 3. Database changes the new code applies by itself at startup

Like the existing provisioning, these run for every farm schema each time the server starts.

### 3a. Three new indexes on `cows`

These are partial indexes, under 1 MB each even at 1,00,000 cows.

- They're created with a plain `CREATE INDEX IF NOT EXISTS`, which briefly blocks writes to that farm's `cows` table while it builds. That takes milliseconds for normal herds.
- For a very large farm, pre-create them once, without blocking, with the same names:

```sql
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_q_cows_block_status_active ON <farm>.cows (block_id, status) WHERE is_active;
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_q_cows_admin_status_active ON <farm>.cows (admin_id, status, has_calf) WHERE is_active;
CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_q_cows_admin_insurance ON <farm>.cows (admin_id, insurance_expiry_date)
  WHERE is_active AND insurance_expiry_date IS NOT NULL;
```

### 3b. Milk summary (only with `MILK_SUMMARY=on`)

With `MILK_SUMMARY=on`, the first start of the new code **rebuilds each farm's milk summary once**:

- it adds the new `milk_month_summary` table and the new statement-level triggers;
- the rebuild is an exact recount from the milk table;
- milk writes for that farm wait while it runs: about 9 s at 7,00,000 entries locally, milliseconds for normal farms;
- start the new version at a quiet time.

**It also fixes an existing counting error.** The previous trigger miscounted distinct cows whenever one statement wrote several entries of the same cow (for example deleting a cow). That affected `cow_count` in `milk_daily_summary`. The rebuild corrects all existing counts.

**Check afterwards:**

```
node migrations/2026-11-27_milk_daily_summary.js --status
```

It must show `ok: true`, and `trigger: true` (the full trigger set) for every farm.

**Don't mix code versions on one database.** After the new triggers are installed, don't let an **older** server version rebuild the summary. Its rebuild would put back the old per-row counting next to the new statement triggers, and distinct-cow counts would be counted twice.

- Normal requests from an old version are harmless.
- To roll back the code, first run `node migrations/2026-11-27_milk_daily_summary.js --rollback`. That removes the summary, and the report endpoints fall back to their raw queries.

If `MILK_SUMMARY` is off in production, none of 3b happens. The reports then use their original queries.

---

### 3c. Idempotent writes (offline sync safety)

At startup the backend creates `public.api_idempotency`.

- **What it stores:** the response of every write sent with an `Idempotency-Key` header, kept for 7 days and cleaned up hourly.
- **Why:** the mobile app sends this key with every save. If a timed-out save is replayed from the offline queue, the server returns the first response instead of creating the record again.
- **Requests without the key** behave exactly as before.
- **CORS:** the allowed request headers now include `Idempotency-Key`.
- **Order matters:** deploy the **backend before the new web app**. The old backend's CORS would block the new header, and saves from the browser would fail. Mobile apps aren't affected by CORS, and the old backend simply ignores the header.

## 4. Recommended order

1. Check that the production environment has all five `DB_*` settings for the current database (section 1).
2. Add `REDIS_ENABLED=false` and the other `REDIS_*` settings to the production environment.
3. Deploy the new **backend** at a quiet time, before releasing the new web or mobile app (section 3c). Check:
   - the startup log has no `❌`;
   - `--status` of the milk-summary migration shows `ok: true` (if `MILK_SUMMARY=on`);
   - the app works: login, dashboard, milk entry, reports.
4. Set `REDIS_ENABLED=true`, restart, and run the Redis checks in section 2.
5. Watch `GET /api/super-admin/cache-stats` and `/api/super-admin/metrics` for a day: hit rate, errors, breaker state.

---

## 5. Open security items, not fixed in this change

- **Super-admin passwords are stored and compared in plain text** (`public.super_admins.password`; the login in `server.js` compares strings directly). They should be hashed with bcrypt like admin and staff passwords.
- `pagination.js` falls back to the cursor-signing key `'calviq'` when `JWT_SECRET_KEY` is missing. That's harmless while `JWT_SECRET_KEY` is set, as it must be.
