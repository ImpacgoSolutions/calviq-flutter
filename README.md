# Calviq — Dairy Farm Management

Calviq is a dairy farm management system. This repository holds the Flutter app and its Node.js backend, the same code that runs in production.

| Part | Folder | Production |
|---|---|---|
| **App**: Flutter, for Android, iOS and web | `lib/`, `assets/`, `android/`, `ios/`, `web/` | web: https://calviq.impacgo.com |
| **Backend**: Node.js, Express, PostgreSQL, Redis | `calviq_server-production-main/` | API: https://api.dfms.impacgo.com/api |

The backend folder is the same code as the production repository `impacgodeveloper/calviq_server-production` (`main`).

---

## Repository layout

```
lib/                          Flutter app source
  screens/                    UI screens (reports in screens/health/reports, offline queue UI in screens/sync)
  services/                   API client, offline queue (sync_service.dart), local SQLite (local_db_service.dart)
  utils/constants.dart        API base URL (set at build time, see below)
assets/translations/          16 languages (en is complete; others fall back to English for missing keys)
test/                         Flutter tests (unit + widget; report screens use test/fixtures)
env/                          build-time settings: test.json (local backend), test_android_emulator.json
calviq_server-production-main/
  server.js                   API server
  utils/                      cache (Redis), idempotency, milk summary, pagination, exports, metrics …
  migrations/                 optional one-off database migrations
  scripts/cache-invalidate.js clear cached responses after manual SQL
  deploy.sh                   safe one-command deploy on the Ubuntu server
  docs/                       REDIS.md, REPORT_QUERY_OPTIMIZATION.md, PRODUCTION_DEPLOYMENT.md, benchmarks/
  .env.example                every server setting, no values
brochure_source/              marketing brochure source
```

**Never committed:** `.env` and `.env.*` files (except the `*.example` templates), `firebase-service-account.json`, the Android signing keystore and `key.properties`, `node_modules/`, build output and `debug-info/`.

---

## App (Flutter)

**Requirements:** Flutter 3.41 (stable) and Dart 3.11.

```bash
flutter pub get

# run against your LOCAL test backend (http://localhost:3000/api)
flutter run -d chrome --dart-define-from-file=env/test.json

# production build: no --dart-define, the app then talks to https://api.dfms.impacgo.com/api
flutter build web --release
flutter build appbundle --release        # Android (see "Known issues")
```

**Offline (mobile):**
- Saves made without internet are queued in SQLite and sent when the connection returns.
- Each save carries an `Idempotency-Key`, so a replayed save is never stored twice.
- Saves are never dropped silently. If the login expires, they wait for the next login. Rejected saves appear on the **Unsent saves** screen (retry / discard).
- There is no offline mode on web.

**Tests:**
```bash
flutter test
```

---

## Backend (Node.js)

**Requirements:** Node.js 20 or newer, PostgreSQL, and Redis (optional).

```bash
cd calviq_server-production-main
npm ci
cp .env.test.example .env.test     # fill in DB_* and JWT_SECRET_KEY for the TEST database
npm run start:test                 # http://localhost:3000, uses .env.test
curl -s localhost:3000/api/health  # {"ok":true,"db":true,"redis":...}
```

**Settings:**
- Everything comes from `.env` (production) or `.env.<APP_ENV>` (for example `.env.test`). `.env.example` lists every setting.
- All `DB_*` values are **required**. There are no built-in database credentials, and the server refuses to start without them.
- `REDIS_ENABLED=true` turns on the response cache. The API works the same without Redis.

**Tests:**
```bash
npm test                    # unit tests
npm run test:cache          # cache unit tests (+ API tests with test logins)
npm run test:cache:local    # live Redis API tests against a local database (.env.bench)
npm run bench:cache         # performance benchmark, local only
```

---

## Deploying the backend (production server)

The server is Ubuntu with pm2. Production app `calviq` (port 3000) runs from a git checkout of `impacgodeveloper/calviq_server-production`. Test app `calviq-test` (port 3003) runs from `impacgo-solutions/calviq_server-test`.

```bash
cd <app folder on the server>
./deploy.sh --check     # pre-flight only, changes nothing
./deploy.sh main        # deploy
```

`deploy.sh` does the following:
- checks the settings;
- backs up `.env`, the Firebase key and `node_modules`;
- installs packages and restarts the app;
- checks `GET /api/health`;
- **rolls back automatically** if anything fails.

Full guide: `calviq_server-production-main/docs/PRODUCTION_DEPLOYMENT.md`.

**nginx in front of the API** must allow these, for the web app:

```
Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS
Access-Control-Allow-Headers: Authorization, Content-Type, X-Requested-With, Idempotency-Key
```

Without `PATCH` and `Idempotency-Key`, saves and edits from the website are blocked by the browser.

**Deploying the web app:**
1. `flutter build web --release`
2. Back up `/var/www/apps/calviq` on the server.
3. Copy `build/web/*` into it.

---

## Known issues

- **Android release build:** the Android Gradle Plugin 9 setup in `android/` is not compatible with Flutter 3.41's old build-file format. Update Flutter, or opt out of `android.newDsl`, before building an APK or AAB.
- **Translations:** languages other than English are missing about 300 older keys, which show in English.
- **Super-admin passwords** are stored in plain text (`public.super_admins`). They should be hashed with bcrypt.
- **Desktop folders** (`macos/`, `windows/`, parts of `linux/`) were removed. Restore them from commit `cc66c37` if desktop builds are needed.

## Documentation

- Redis cache: `calviq_server-production-main/docs/REDIS.md`
- Report performance: `calviq_server-production-main/docs/REPORT_QUERY_OPTIMIZATION.md`
- Production deployment: `calviq_server-production-main/docs/PRODUCTION_DEPLOYMENT.md`
- Benchmarks: `calviq_server-production-main/docs/benchmarks/`
