// export_jobs: PostgreSQL-backed job queue (no Redis). One row per export.
// Tenant identity (admin_id, schema_name, user_id) always comes from the
// verified token, never from the client.
const crypto = require('crypto');

const ACTIVE = ['queued', 'processing'];

async function ensureSchema(pool) {
  await pool.query(`
    CREATE TABLE IF NOT EXISTS public.export_jobs (
      id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      admin_id      uuid NOT NULL,
      schema_name   text NOT NULL,
      user_id       text,
      user_role     text,
      report_type   text NOT NULL,
      format        text NOT NULL,
      params        jsonb NOT NULL DEFAULT '{}'::jsonb,
      status        text NOT NULL DEFAULT 'queued',
      progress      int  NOT NULL DEFAULT 0,
      row_count     int  NOT NULL DEFAULT 0,
      total_rows    int,
      file_path     text,
      file_name     text,
      file_size     bigint,
      error         text,
      attempts      int  NOT NULL DEFAULT 0,
      max_attempts  int  NOT NULL DEFAULT 3,
      next_run_at   timestamptz NOT NULL DEFAULT now(),
      locked_by     text,
      heartbeat_at  timestamptz,
      dedupe_key    text NOT NULL,
      created_at    timestamptz NOT NULL DEFAULT now(),
      started_at    timestamptz,
      completed_at  timestamptz,
      expires_at    timestamptz
    )`);
  await pool.query(`CREATE INDEX IF NOT EXISTS idx_export_jobs_admin_created ON public.export_jobs (admin_id, created_at DESC, id DESC)`);
  await pool.query(`CREATE INDEX IF NOT EXISTS idx_export_jobs_queue ON public.export_jobs (status, next_run_at) WHERE status IN ('queued','processing')`);
  // one identical export in flight per user — enforced by the database (race-safe)
  await pool.query(`CREATE UNIQUE INDEX IF NOT EXISTS uq_export_jobs_dedupe_active ON public.export_jobs (dedupe_key) WHERE status IN ('queued','processing')`);
  await pool.query(`CREATE INDEX IF NOT EXISTS idx_export_jobs_expiry ON public.export_jobs (expires_at) WHERE file_path IS NOT NULL`);
}

function dedupeKey(t, reportType, format, params) {
  return crypto.createHash('sha256').update(JSON.stringify([t.admin_id, t.user_id, reportType, format, params])).digest('hex');
}

// Returns { job, duplicate }
async function createJob(pool, t, reportType, format, params) {
  const key = dedupeKey(t, reportType, format, params);
  const ins = await pool.query(
    `INSERT INTO public.export_jobs (admin_id, schema_name, user_id, user_role, report_type, format, params, dedupe_key)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
     ON CONFLICT (dedupe_key) WHERE status IN ('queued','processing') DO NOTHING
     RETURNING *`,
    [t.admin_id, t.schema_name, t.user_id, t.user_role, reportType, format, params, key]);
  if (ins.rows[0]) return { job: ins.rows[0], duplicate: false };
  const ex = await pool.query(`SELECT * FROM public.export_jobs WHERE dedupe_key = $1 AND status IN ('queued','processing') LIMIT 1`, [key]);
  return { job: ex.rows[0], duplicate: true };
}

async function countActive(pool, adminId) {
  return (await pool.query(`SELECT COUNT(*)::int n FROM public.export_jobs WHERE admin_id = $1 AND status IN ('queued','processing')`, [adminId])).rows[0].n;
}

// Visible jobs: farm admins see all of their farm's exports, staff only their own.
function visibility(t, params, alias = '') {
  const a = alias ? alias + '.' : '';
  params.push(t.admin_id);
  let cond = `${a}admin_id = $${params.length}`;
  if (t.user_role !== 'admin') { params.push(String(t.user_id)); cond += ` AND ${a}user_id = $${params.length}`; }
  return cond;
}

async function getJob(pool, t, id) {
  const params = [id];
  const r = await pool.query(`SELECT * FROM public.export_jobs WHERE id = $1 AND ${visibility(t, params)}`, params);
  return r.rows[0] || null;
}

// Worker: claim the oldest due job (safe with several workers)
async function claim(pool, workerId) {
  const r = await pool.query(
    `UPDATE public.export_jobs SET status = 'processing', locked_by = $1, heartbeat_at = now(),
            started_at = COALESCE(started_at, now()), attempts = attempts + 1, error = NULL
      WHERE id = (SELECT id FROM public.export_jobs WHERE status = 'queued' AND next_run_at <= now()
                  ORDER BY created_at FOR UPDATE SKIP LOCKED LIMIT 1)
      RETURNING *`, [workerId]);
  return r.rows[0] || null;
}

// Jobs whose worker died (no heartbeat for 2 min) go back to the queue
async function recoverStale(pool) {
  const r = await pool.query(
    `UPDATE public.export_jobs SET status = 'queued', locked_by = NULL, next_run_at = now()
      WHERE status = 'processing' AND heartbeat_at < now() - interval '2 minutes' AND attempts < max_attempts RETURNING id`);
  await pool.query(
    `UPDATE public.export_jobs SET status = 'failed', error = COALESCE(error, 'worker stopped responding')
      WHERE status = 'processing' AND heartbeat_at < now() - interval '2 minutes' AND attempts >= max_attempts`);
  return r.rowCount;
}

async function heartbeat(pool, id, rowCount, totalRows) {
  const r = await pool.query(
    `UPDATE public.export_jobs SET heartbeat_at = now(), row_count = $2,
            progress = CASE WHEN $3::int > 0 THEN LEAST(99, ($2 * 100 / $3::int)) ELSE progress END
      WHERE id = $1 RETURNING status`, [id, rowCount, totalRows || 0]);
  return r.rows[0]?.status;
}

async function setTotal(pool, id, total) {
  await pool.query(`UPDATE public.export_jobs SET total_rows = $2 WHERE id = $1`, [id, total]);
}

async function complete(pool, id, { filePath, fileName, fileSize, rowCount }, retentionHours) {
  const r = await pool.query(
    `UPDATE public.export_jobs SET status = 'completed', progress = 100, row_count = $2, file_path = $3, file_name = $4,
            file_size = $5, completed_at = now(), expires_at = now() + make_interval(hours => $6::int), locked_by = NULL
      WHERE id = $1 AND status = 'processing' RETURNING *`, [id, rowCount, filePath, fileName, fileSize, retentionHours]);
  return r.rows[0] || null;
}

// Retry with exponential backoff (30 s, 2 min, …) until max_attempts
async function fail(pool, job, message) {
  const retry = job.attempts < job.max_attempts;
  await pool.query(
    `UPDATE public.export_jobs SET status = $2, error = $3, locked_by = NULL,
            next_run_at = now() + make_interval(secs => $4::int)
      WHERE id = $1 AND status = 'processing'`,
    [job.id, retry ? 'queued' : 'failed', String(message).slice(0, 500), retry ? 30 * Math.pow(4, job.attempts - 1) : 0]);
  return retry;
}

async function cancel(pool, t, id) {
  const params = [id];
  const r = await pool.query(
    `UPDATE public.export_jobs SET status = 'cancelled', completed_at = now()
      WHERE id = $1 AND status IN ('queued','processing') AND ${visibility(t, params)} RETURNING *`, params);
  return r.rows[0] || null;
}

module.exports = { ensureSchema, createJob, countActive, getJob, claim, recoverStale, heartbeat, setTotal, complete, fail, cancel, visibility, ACTIVE, dedupeKey };
