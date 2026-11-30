// /api/exports — asynchronous report exports (REPORT_EXPORT_AUDIT.md §3.2).
const fs = require('fs');
const path = require('path');
const { REPORTS } = require('./definitions');
const store = require('./store');
const { cfg } = require('./runner');
const { validateFilterValue, isValidDate, parsePagination, runPaginatedQuery, sendPage,
        isPaginationError, sendPaginationError, PaginationError } = require('../pagination');

const MAX_ACTIVE_PER_FARM = parseInt(process.env.EXPORT_MAX_ACTIVE || '5', 10);
const MAX_RANGE_DAYS = 3660;

const tokenCtx = req => ({ admin_id: req.admin_id, schema_name: req.schema_name, user_id: String(req.userId || ''), user_role: req.userRole });

// Public view of a job (never exposes file paths)
function view(j) {
  return {
    job_id: j.id, report_type: j.report_type, report_title: REPORTS[j.report_type]?.title || j.report_type,
    format: j.format, params: j.params, status: j.status, progress: j.progress, row_count: j.row_count,
    total_rows: j.total_rows, file_name: j.file_name, file_size: j.file_size !== null && j.file_size !== undefined ? Number(j.file_size) : null,
    error: j.status === 'failed' ? (j.error || 'Export failed') : null, attempts: j.attempts,
    created_at: j.created_at, completed_at: j.completed_at, expires_at: j.expires_at,
    download_url: j.status === 'completed' && j.file_path ? `/api/exports/${j.id}/download` : null,
  };
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const badId = (res) => res.status(404).json({ success: false, message: 'Export not found' });

module.exports = function mountExportRoutes(app, { pool, verifyToken }) {
  // Export catalogue for the app (types, titles, filters)
  app.get('/api/exports/types', verifyToken, (req, res) => {
    res.json({ success: true, data: Object.values(REPORTS).map(r => ({
      report_type: r.key, module: r.module, title: r.title, formats: ['xlsx', 'csv'],
      date_filter: true, filters: Object.fromEntries(Object.entries(r.filters).map(([k, f]) => [k, f.type])),
    })) });
  });

  // Create an export job
  app.post('/api/exports', verifyToken, async (req, res) => {
    try {
      const b = req.body || {};
      const def = REPORTS[String(b.report_type || '')];
      if (!def) throw new PaginationError(`report_type must be one of: ${Object.keys(REPORTS).join(', ')}`, 'INVALID_EXPORT');
      const format = String(b.format || 'xlsx').toLowerCase();
      if (!['xlsx', 'csv'].includes(format)) throw new PaginationError('format must be xlsx or csv', 'INVALID_EXPORT');
      const params = {};
      for (const k of ['start_date', 'end_date']) {
        if (b[k] === undefined || b[k] === null || b[k] === '') continue;
        if (!isValidDate(String(b[k]))) throw new PaginationError(`${k} must be YYYY-MM-DD`, 'INVALID_EXPORT');
        params[k] = String(b[k]);
      }
      if (params.start_date && params.end_date) {
        if (params.start_date > params.end_date) throw new PaginationError('start_date must be on or before end_date', 'INVALID_EXPORT');
        if ((Date.parse(params.end_date) - Date.parse(params.start_date)) / 864e5 > MAX_RANGE_DAYS) throw new PaginationError('date range is too long (max 10 years)', 'INVALID_EXPORT');
      }
      const filters = {};
      const given = b.filters && typeof b.filters === 'object' ? b.filters : {};
      for (const [k, v] of Object.entries(given)) {
        if (!def.filters[k]) throw new PaginationError(`filter ${k} is not supported for ${def.key}`, 'INVALID_FILTER');
        const val = validateFilterValue(k, v, def.filters[k].type);
        if (val !== undefined) filters[k] = val;
      }
      if (Object.keys(filters).length) params.filters = filters;

      const t = tokenCtx(req);
      if (await store.countActive(pool, t.admin_id) >= MAX_ACTIVE_PER_FARM) {
        return res.status(429).json({ success: false, code: 'TOO_MANY_EXPORTS', message: `At most ${MAX_ACTIVE_PER_FARM} exports can run at the same time. Please wait for one to finish.` });
      }
      const { job, duplicate } = await store.createJob(pool, t, def.key, format, params);
      res.status(duplicate ? 200 : 202).json({ success: true, data: { ...view(job),
        message: duplicate ? 'This export is already in progress.' : 'Your export request has been submitted.' } });
    } catch (err) {
      if (isPaginationError(err)) return sendPaginationError(res, err);
      console.error('POST /api/exports:', err.message);
      res.status(500).json({ success: false, message: 'Could not create the export' });
    }
  });

  // Export history (standard paginated envelope; legacy call = latest 50)
  app.get('/api/exports', verifyToken, async (req, res) => {
    try {
      const t = tokenCtx(req);
      const params = [];
      const cond = store.visibility(t, params);
      const pg = parsePagination(req.query, { force: true, defaultLimit: 50, maxLimit: 100 });
      const result = await runPaginatedQuery(pool, {
        // history: everything except exports that expired more than 7 days ago
        baseSql: `SELECT * FROM public.export_jobs WHERE ${cond} AND (status <> 'expired' OR completed_at > now() - interval '7 days')`,
        params, sort: { column: 'created_at', dir: 'DESC' }, pg });
      result.rows = result.rows.map(view);
      sendPage(res, result);
    } catch (err) {
      if (isPaginationError(err)) return sendPaginationError(res, err);
      console.error('GET /api/exports:', err.message);
      res.status(500).json({ success: false, message: 'Could not load exports' });
    }
  });

  // Status of one export
  app.get('/api/exports/:jobId', verifyToken, async (req, res) => {
    if (!UUID_RE.test(req.params.jobId)) return badId(res);
    try {
      const job = await store.getJob(pool, tokenCtx(req), req.params.jobId);
      if (!job) return badId(res);
      res.json({ success: true, data: view(job) });
    } catch (err) {
      console.error('GET /api/exports/:id:', err.message);
      res.status(500).json({ success: false, message: 'Could not load the export' });
    }
  });

  // Download (authenticated; tenant + owner re-checked on every download)
  app.get('/api/exports/:jobId/download', verifyToken, async (req, res) => {
    if (!UUID_RE.test(req.params.jobId)) return badId(res);
    try {
      const job = await store.getJob(pool, tokenCtx(req), req.params.jobId);
      if (!job) return badId(res);
      if (job.status !== 'completed' || !job.file_path) {
        return res.status(409).json({ success: false, code: 'NOT_READY', message: job.status === 'expired' ? 'This export has expired. Please create it again.' : 'The export is not ready yet.' });
      }
      const fp = path.resolve(job.file_path);
      if (!fp.startsWith(cfg().dir + path.sep) || !fs.existsSync(fp)) return res.status(410).json({ success: false, code: 'GONE', message: 'The export file is no longer available.' });
      res.setHeader('Content-Type', job.format === 'xlsx' ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' : 'text/csv; charset=utf-8');
      res.setHeader('Content-Disposition', `attachment; filename="${job.file_name.replace(/[^\w.\-]/g, '_')}"`);
      res.setHeader('Content-Length', fs.statSync(fp).size);
      res.setHeader('Cache-Control', 'private, no-store');
      fs.createReadStream(fp).on('error', () => res.destroy()).pipe(res);
    } catch (err) {
      console.error('GET /api/exports/:id/download:', err.message);
      if (!res.headersSent) res.status(500).json({ success: false, message: 'Download failed' });
    }
  });

  // Cancel a queued / running export
  app.delete('/api/exports/:jobId', verifyToken, async (req, res) => {
    if (!UUID_RE.test(req.params.jobId)) return badId(res);
    try {
      const job = await store.cancel(pool, tokenCtx(req), req.params.jobId);
      if (!job) {
        const exists = await store.getJob(pool, tokenCtx(req), req.params.jobId);
        return exists ? res.status(409).json({ success: false, code: 'NOT_CANCELLABLE', message: `The export is already ${exists.status}.` }) : badId(res);
      }
      res.json({ success: true, data: view(job) });
    } catch (err) {
      console.error('DELETE /api/exports/:id:', err.message);
      res.status(500).json({ success: false, message: 'Could not cancel the export' });
    }
  });
};
module.exports.view = view;
