// Export worker: claims jobs from export_jobs and writes CSV/XLSX files by
// reading the farm's data in keyset batches. Each batch uses its own short
// pooled connection (never held for the whole export), and the event loop is
// yielded between batches, so API requests keep flowing even in inline mode.
const fs = require('fs');
const path = require('path');
const os = require('os');
const { REPORTS } = require('./definitions');
const { CsvWriter, XlsxWriter } = require('./writers');
const store = require('./store');

const cfg = () => ({
  dir: path.resolve(process.env.EXPORT_DIR || path.join(__dirname, '..', '..', 'exports')),
  batch: Math.max(500, Math.min(20000, parseInt(process.env.EXPORT_BATCH_SIZE || '5000', 10))),
  concurrency: Math.max(1, Math.min(4, parseInt(process.env.EXPORT_CONCURRENCY || '2', 10))),
  retentionHours: Math.max(1, parseInt(process.env.EXPORT_RETENTION_HOURS || '72', 10)),
  pollMs: Math.max(500, parseInt(process.env.EXPORT_POLL_MS || '2000', 10)),
});

const qi = s => '"' + String(s).replace(/"/g, '""') + '"';

// Builds one batch query (pure; exported for tests).
//   phase 'dated': rows with a date, keyset on (date, id) ascending
//   phase 'nulls': rows without a date (only when no date filter), keyset on id
// tenant + date range + exact filters (shared by the batch and count queries)
function baseWhere(def, params) {
  const p = [params.admin_id];
  const where = ['t.admin_id = $1'];
  const dc = def.date.col, cast = def.date.type;
  if (params.start_date) { p.push(params.start_date); where.push(`${dc} >= $${p.length}::date`); }
  if (params.end_date) {
    p.push(params.end_date);
    where.push(cast === 'date' ? `${dc} <= $${p.length}::date` : `${dc} < ($${p.length}::date + 1)`);
  }
  for (const [k, v] of Object.entries(params.filters || {})) {
    const f = def.filters[k];
    p.push(v);
    where.push(`${f.sql}::text = $${p.length}::text`);
  }
  return { p, where };
}

function buildBatchSql(def, params, cursor, phase, batch) {
  const { p, where } = baseWhere(def, params);
  const dc = def.date.col, cast = def.date.type;
  if (phase === 'dated') {
    where.push(`${dc} IS NOT NULL`);
    if (cursor) { p.push(cursor.d, cursor.id); where.push(`(${dc}, t.id) > ($${p.length - 1}::${cast}, $${p.length}::uuid)`); }
  } else {
    where.push(`${dc} IS NULL`);
    if (cursor) { p.push(cursor.id); where.push(`t.id > $${p.length}::uuid`); }
  }
  p.push(batch);
  const cols = def.columns.map(c => `${c.sql} AS ${qi(c.key)}`).join(', ');
  const order = phase === 'dated' ? `${dc} ASC, t.id ASC` : 't.id ASC';
  return {
    sql: `SELECT ${cols}, ${dc}::text AS "__d", t.id::text AS "__id" FROM ${def.from} WHERE ${where.join(' AND ')} ORDER BY ${order} LIMIT $${p.length}`,
    params: p,
  };
}

// Same filters as the export; the count needs only the main table, so the
// name lookups (joins) are skipped unless a filter references them.
function buildCountSql(def, params) {
  const { p, where } = baseWhere(def, params);
  return { sql: `SELECT COUNT(*)::int AS n FROM ${def.from} WHERE ${where.join(' AND ')}`, params: p };
}

// One query on a short-lived tenant-scoped connection
async function tenantQuery(pool, schema, sql, params) {
  const c = await pool.connect();
  try {
    await c.query('BEGIN');
    await c.query(`SET LOCAL search_path TO ${qi(schema)}, public`);
    await c.query(`SET LOCAL statement_timeout = '120s'`);
    const r = await c.query(sql, params);
    await c.query('COMMIT');
    return r;
  } catch (e) {
    try { await c.query('ROLLBACK'); } catch (_) {}
    throw e;
  } finally {
    c.release();
  }
}

const yieldLoop = () => new Promise(r => setImmediate(r));

function fileNameFor(def, job) {
  const pr = job.params || {};
  let period;
  if (pr.start_date && pr.end_date && pr.start_date.slice(0, 7) === pr.end_date.slice(0, 7) &&
      pr.start_date.endsWith('-01')) period = pr.start_date.slice(0, 7);
  else if (pr.start_date || pr.end_date) period = `${pr.start_date || 'start'}_to_${pr.end_date || 'today'}`;
  else period = new Date().toISOString().slice(0, 10);
  return `CalviQ_${def.file}_${period}.${job.format}`;
}

async function runJob(pool, job, opts = {}) {
  const c = { ...cfg(), ...opts };
  const def = REPORTS[job.report_type];
  if (!def) throw new Error(`unknown report type ${job.report_type}`);
  // tenant re-validation: the schema must still belong to this farm
  const own = await pool.query(`SELECT schema_name FROM public.admins WHERE id = $1 AND deleted_at IS NULL`, [job.admin_id]);
  if (!own.rows[0] || own.rows[0].schema_name !== job.schema_name) throw new Error('tenant no longer valid');

  const params = { ...(job.params || {}), admin_id: job.admin_id };
  const cq = buildCountSql(def, params);
  const total = (await tenantQuery(pool, job.schema_name, cq.sql, cq.params)).rows[0].n;
  await store.setTotal(pool, job.id, total);

  const tenantDir = path.join(c.dir, job.schema_name.replace(/[^a-z0-9_]/gi, '_'));
  fs.mkdirSync(tenantDir, { recursive: true });
  const finalPath = path.join(tenantDir, `${job.id}.${job.format}`);
  const tmpPath = finalPath + '.part';
  const writer = job.format === 'xlsx' ? new XlsxWriter(tmpPath, def.columns, def.title) : new CsvWriter(tmpPath, def.columns);

  let rows = 0;
  try {
    const phases = params.start_date || params.end_date ? ['dated'] : ['dated', 'nulls'];
    for (const phase of phases) {
      let cursor = null;
      for (;;) {
        const q = buildBatchSql(def, params, cursor, phase, c.batch);
        const res = await tenantQuery(pool, job.schema_name, q.sql, q.params);
        if (res.rows.length) {
          await writer.writeRows(res.rows);
          rows += res.rows.length;
          const last = res.rows[res.rows.length - 1];
          cursor = { d: last.__d, id: last.__id };
        }
        const status = await store.heartbeat(pool, job.id, rows, total);
        if (status !== 'processing') throw Object.assign(new Error('cancelled'), { cancelled: true });
        if (res.rows.length < c.batch) break;
        await yieldLoop();
      }
    }
    await writer.finish();
    fs.renameSync(tmpPath, finalPath);
    const size = fs.statSync(finalPath).size;
    const done = await store.complete(pool, job.id, { filePath: finalPath, fileName: fileNameFor(def, job), fileSize: size, rowCount: rows }, c.retentionHours);
    if (!done) { fs.rmSync(finalPath, { force: true }); throw Object.assign(new Error('cancelled'), { cancelled: true }); }
    return done;
  } catch (e) {
    writer.abort();
    fs.rmSync(tmpPath, { force: true });
    throw e;
  }
}

// Background loop. notify(job) is called after a successful export.
function startWorker(pool, { notify, log = console } = {}) {
  const c = cfg();
  const workerId = `${os.hostname()}:${process.pid}`;
  let running = 0, stopped = false, timer = null;

  async function tick() {
    if (stopped) return;
    try {
      await store.recoverStale(pool);
      while (running < c.concurrency && !stopped) {
        const job = await store.claim(pool, workerId);
        if (!job) break;
        running++;
        runJob(pool, job)
          .then(async done => { log.log(`📦 export ${job.id} ${job.report_type} ${job.format}: ${done.row_count} rows`); if (notify) await notify(done).catch(() => {}); })
          .catch(async e => {
            if (e.cancelled) { log.log(`⏹ export ${job.id} cancelled`); return; }
            const retry = await store.fail(pool, job, e.message).catch(() => false);
            log.error(`❌ export ${job.id} failed (attempt ${job.attempts}${retry ? ', will retry' : ''}): ${e.message}`);
          })
          .finally(() => { running--; });
      }
    } catch (e) {
      log.error('export worker:', e.message);
    }
    timer = setTimeout(tick, c.pollMs);
  }
  timer = setTimeout(tick, 1000);
  return { stop() { stopped = true; clearTimeout(timer); }, get running() { return running; } };
}

// Retention: delete expired files, mark jobs expired; also remove files of
// cancelled/failed jobs and orphan .part files older than a day.
async function cleanup(pool, log = console) {
  const c = cfg();
  // capture the OLD path (RETURNING would give the new NULL value)
  const r = await pool.query(
    `WITH due AS (
       SELECT id, file_path FROM public.export_jobs
        WHERE file_path IS NOT NULL AND (expires_at < now() OR status IN ('cancelled','failed'))
        FOR UPDATE SKIP LOCKED)
     UPDATE public.export_jobs j
        SET status = CASE WHEN j.status = 'completed' THEN 'expired' ELSE j.status END, file_path = NULL
       FROM due WHERE j.id = due.id
     RETURNING due.file_path`);
  let removed = 0;
  for (const row of r.rows) {
    const fp = path.resolve(row.file_path);
    if (fp.startsWith(c.dir + path.sep)) { fs.rmSync(fp, { force: true }); removed++; }
  }
  if (fs.existsSync(c.dir)) {
    // live files = completed jobs that still own a file
    const live = new Set((await pool.query(`SELECT file_path FROM public.export_jobs WHERE file_path IS NOT NULL`)).rows.map(x => path.resolve(x.file_path)));
    for (const d of fs.readdirSync(c.dir)) {
      const dir = path.join(c.dir, d);
      if (!fs.statSync(dir).isDirectory()) continue;
      for (const f of fs.readdirSync(dir)) {
        const fp = path.join(dir, f);
        const age = Date.now() - fs.statSync(fp).mtimeMs;
        // unfinished temp files (crashed worker) after a day; finished files no job owns after an hour
        if ((f.endsWith('.part') && age > 24 * 3600e3) || (!f.endsWith('.part') && !live.has(path.resolve(fp)) && age > 3600e3)) {
          fs.rmSync(fp, { force: true }); removed++;
        }
      }
    }
  }
  if (removed) log.log(`🧹 export cleanup: removed ${removed} file(s)`);
  return removed;
}

module.exports = { startWorker, runJob, cleanup, buildBatchSql, buildCountSql, fileNameFor, cfg };
