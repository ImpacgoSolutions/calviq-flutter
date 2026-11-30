// Idempotent writes (offline sync safety).
//
// The mobile app sends every POST/PUT/PATCH/DELETE with an `Idempotency-Key`
// header (a random id per user action). When the same action reaches the API
// twice — a request that timed out on a bad connection but was in fact processed,
// then replayed from the offline queue — the second one is NOT executed again:
// the stored response of the first is returned (header `Idempotent-Replayed: true`).
//
// • Scope: the key is stored per account (admin_id + user id from the JWT), so
//   two accounts can never collide or read each other's responses.
// • Requests without the header behave exactly as before.
// • Same key, different method/path → 422 IDEMPOTENCY_KEY_REUSED (client bug).
// • Same key while the first request is still running → 409 IDEMPOTENCY_IN_PROGRESS
//   (the client retries later and then gets the stored response).
// • 5xx responses are not stored: the action can be retried.
// • A start that never finished (process crash) is retried after STALE_MS.
// • Keys are kept KEEP_DAYS days (cleanup runs hourly).
// • If the idempotency table is unavailable, requests proceed without it (logged).
const jwt = require('jsonwebtoken');

const TABLE = 'public.api_idempotency';
const KEY_RE = /^[A-Za-z0-9_-]{8,100}$/;
const WRITE = new Set(['POST', 'PUT', 'PATCH', 'DELETE']);
const MAX_BODY = 256 * 1024;   // larger bodies are not stored (replay answers with a short marker)
const STALE_MS = 5 * 60 * 1000;
const KEEP_DAYS = 7;

async function ensureTable(pool) {
  await pool.query(`CREATE TABLE IF NOT EXISTS ${TABLE} (
    scope        text        NOT NULL,
    idem_key     text        NOT NULL,
    method       text        NOT NULL,
    path         text        NOT NULL,
    status       int,
    content_type text,
    body         text,
    created_at   timestamptz NOT NULL DEFAULT now(),
    completed_at timestamptz,
    PRIMARY KEY (scope, idem_key))`);
  await pool.query(`CREATE INDEX IF NOT EXISTS api_idempotency_created_idx ON ${TABLE} (created_at)`);
}

async function cleanup(pool, days = KEEP_DAYS) {
  const r = await pool.query(`DELETE FROM ${TABLE} WHERE created_at < now() - make_interval(days => $1)`, [days]);
  return r.rowCount;
}

function scopeOf(req, secret) {
  const h = req.headers.authorization || '';
  const token = h.startsWith('Bearer ') ? h.slice(7) : null;
  if (!token || !secret) return null;
  try {
    const d = jwt.verify(token, secret);
    const owner = d.admin_id || d.super_admin_id || '';
    const user = d.userId || d.super_admin_id || '';
    return owner || user ? `${owner}:${user}` : null;
  } catch (_) { return null; } // invalid token: the route itself answers 401/403
}

function createIdempotencyMiddleware({ pool, secret = process.env.JWT_SECRET_KEY, log = console } = {}) {
  let available = true;
  const ready = ensureTable(pool).catch(e => { available = false; log.error(`⚠️  idempotency disabled: ${e.message}`); });
  const timer = setInterval(() => { cleanup(pool).catch(() => {}); }, 60 * 60 * 1000);
  if (timer.unref) timer.unref();

  async function middleware(req, res, next) {
    const key = req.headers['idempotency-key'];
    if (!key || !WRITE.has(req.method)) return next();
    if (!KEY_RE.test(String(key))) {
      return res.status(400).json({ success: false, code: 'IDEMPOTENCY_KEY_INVALID', message: 'Idempotency-Key must be 8–100 characters of A–Z, a–z, 0–9, _ or -' });
    }
    const scope = scopeOf(req, secret);
    if (!scope) return next();
    await ready;
    if (!available) return next();
    const path = req.originalUrl.split('?')[0];

    let claimed = false;
    try {
      for (let attempt = 0; attempt < 2 && !claimed; attempt++) {
        const ins = await pool.query(
          `INSERT INTO ${TABLE} (scope, idem_key, method, path) VALUES ($1, $2, $3, $4)
           ON CONFLICT (scope, idem_key) DO NOTHING RETURNING 1`, [scope, key, req.method, path]);
        if (ins.rowCount) { claimed = true; break; }
        const { rows: [row] } = await pool.query(
          `SELECT method, path, status, content_type, body, completed_at,
                  (now() - created_at) > make_interval(secs => $3) AS stale
             FROM ${TABLE} WHERE scope = $1 AND idem_key = $2`, [scope, key, STALE_MS / 1000]);
        if (!row) continue; // removed meanwhile (5xx or cleanup): try to claim again
        if (row.method !== req.method || row.path !== path) {
          return res.status(422).json({ success: false, code: 'IDEMPOTENCY_KEY_REUSED', message: 'This Idempotency-Key was already used for a different request' });
        }
        if (row.completed_at) {
          res.set('Idempotent-Replayed', 'true');
          if (row.body === null) return res.status(row.status).json({ success: row.status < 400, idempotent_replay: true });
          if (row.content_type) res.type(row.content_type);
          return res.status(row.status).send(row.body);
        }
        if (row.stale) { // the first attempt never finished (crash): allow a new one
          await pool.query(`DELETE FROM ${TABLE} WHERE scope = $1 AND idem_key = $2 AND completed_at IS NULL`, [scope, key]);
          continue;
        }
        res.set('Retry-After', '5');
        return res.status(409).json({ success: false, code: 'IDEMPOTENCY_IN_PROGRESS', message: 'The same request is still being processed' });
      }
      if (!claimed) return next(); // could not claim twice in a row: proceed unprotected rather than fail
    } catch (e) {
      log.error(`⚠️  idempotency check failed, request proceeds without it: ${e.message}`);
      return next();
    }

    // Capture what the route sends, store it when the response is finished.
    let captured = null;
    const origSend = res.send.bind(res);
    res.send = (body) => {
      if (captured === null && body !== undefined) captured = Buffer.isBuffer(body) ? body.toString('utf8') : (typeof body === 'string' ? body : JSON.stringify(body));
      return origSend(body);
    };
    let settled = false;
    const settle = () => {
      if (settled) return;
      settled = true;
      const status = res.statusCode;
      const q = (!res.writableFinished || status >= 500)
        // failed or aborted: forget the key so the client can retry the action
        ? pool.query(`DELETE FROM ${TABLE} WHERE scope = $1 AND idem_key = $2 AND completed_at IS NULL`, [scope, key])
        : pool.query(`UPDATE ${TABLE} SET status = $3, content_type = $4, body = $5, completed_at = now()
                       WHERE scope = $1 AND idem_key = $2`,
                     [scope, key, status, (res.get('Content-Type') || '').split(';')[0] || null,
                      captured !== null && Buffer.byteLength(captured) <= MAX_BODY ? captured : null]);
      q.catch(e => log.error(`⚠️  idempotency store failed: ${e.message}`));
    };
    res.on('finish', settle);
    res.on('close', settle);
    next();
  }
  middleware.ready = () => ready;
  middleware.stop = () => clearInterval(timer);
  return middleware;
}

module.exports = { createIdempotencyMiddleware, ensureTable, cleanup, TABLE, KEY_RE };
