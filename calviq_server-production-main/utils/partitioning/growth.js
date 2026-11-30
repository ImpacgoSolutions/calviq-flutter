// R2 — database growth monitor (PARTITIONING_AUDIT.md §5). Read-only.
// Per farm schema: largest tables (rows, table/index size), rows added in the
// last 30 days, average per month over the last 6 months, a months-to-threshold
// projection, and a flag when the partitioning revisit threshold is reached.
//
// Thresholds (from the audit): a single farm table above ~20 M rows or ~5 GB.
// "watch" from 50 % of either threshold or when projected to reach it within 12 months.

const ROW_LIMIT = 20_000_000;
const BYTE_LIMIT = 5 * 1024 ** 3;

// Date column used to measure growth for the history tables (when present).
const GROWTH_COL = {
  milk_production_entries: 'entry_date', feed_consumption_entries: 'entry_date', herd_events: 'event_date',
  treatments: 'treatment_date', vaccinations: 'scheduled_date', finance_transactions: 'transaction_date',
  inventory_transactions: 'transaction_date', weight_records: 'weigh_date', reproduction_records: 'event_date',
  bcs_records: 'score_date', animal_movements: 'movement_date', vet_visits: 'visit_date', issues_reports: 'created_at',
};
const qi = s => '"' + String(s).replace(/"/g, '""') + '"';

function assess(rows, bytes, perMonth) {
  const monthsTo = perMonth > 0 ? Math.max(0, Math.round(Math.min((ROW_LIMIT - rows) / perMonth,
    bytes > 0 && rows > 0 ? (BYTE_LIMIT - bytes) / (perMonth * bytes / rows) : Infinity))) : null;
  let level = 'ok';
  if (rows >= ROW_LIMIT || bytes >= BYTE_LIMIT) level = 'partition';
  else if (rows >= ROW_LIMIT / 2 || bytes >= BYTE_LIMIT / 2 || (monthsTo !== null && monthsTo <= 12)) level = 'watch';
  return { level, months_to_threshold: monthsTo };
}

// Exact counts are cheap below this; above it the planner estimate is used.
const EXACT_UNDER = 1_000_000;

async function farmReport(pool, schema, top) {
  const c = await pool.connect();
  try {
    await c.query('BEGIN READ ONLY');
    await c.query(`SET LOCAL statement_timeout = '20s'`);
    // relkind r = table, p = partitioned parent (sizes summed over its partitions)
    const t = (await c.query(`
      SELECT c.relname AS name, c.relkind,
             CASE WHEN c.relkind = 'p' THEN (SELECT COALESCE(SUM(GREATEST(p.reltuples,0)),0) FROM pg_inherits i JOIN pg_class p ON p.oid = i.inhrelid WHERE i.inhparent = c.oid)
                  ELSE GREATEST(c.reltuples, 0) END::bigint AS est_rows,
             CASE WHEN c.relkind = 'p' THEN (SELECT COALESCE(SUM(pg_relation_size(p.oid)),0) FROM pg_inherits i JOIN pg_class p ON p.oid = i.inhrelid WHERE i.inhparent = c.oid)
                  ELSE pg_relation_size(c.oid) END::bigint AS table_bytes,
             CASE WHEN c.relkind = 'p' THEN (SELECT COALESCE(SUM(pg_indexes_size(p.oid)),0) FROM pg_inherits i JOIN pg_class p ON p.oid = i.inhrelid WHERE i.inhparent = c.oid)
                  ELSE pg_indexes_size(c.oid) END::bigint AS index_bytes,
             (SELECT COUNT(*) FROM pg_inherits i WHERE i.inhparent = c.oid)::int AS partitions
        FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
       WHERE n.nspname = $1 AND c.relkind IN ('r','p') AND NOT c.relispartition
         AND c.relname NOT LIKE '%\\_unpartitioned\\_bak'
       `, [schema])).rows;
    const tables = t.map(r => ({ ...r, est_rows: Number(r.est_rows), table_bytes: Number(r.table_bytes), index_bytes: Number(r.index_bytes) }))
      .sort((a, b) => (b.table_bytes + b.index_bytes) - (a.table_bytes + a.index_bytes) || b.est_rows - a.est_rows);
    const cols = new Map((await c.query(`SELECT table_name, column_name FROM information_schema.columns WHERE table_schema = $1`, [schema])).rows
      .map(r => [`${r.table_name}.${r.column_name}`, true]));
    const out = [];
    for (const r of tables.slice(0, top)) {
      const S = `${qi(schema)}.${qi(r.name)}`;
      const rows = r.est_rows < EXACT_UNDER ? Number((await c.query(`SELECT COUNT(*)::bigint n FROM ${S}`)).rows[0].n) : r.est_rows;
      const col = GROWTH_COL[r.name] && cols.has(`${r.name}.${GROWTH_COL[r.name]}`) ? GROWTH_COL[r.name] : (cols.has(`${r.name}.created_at`) ? 'created_at' : null);
      let last30 = null, perMonth = null;
      if (col) {
        const g = (await c.query(`SELECT COUNT(*) FILTER (WHERE ${qi(col)} >= CURRENT_DATE - 30 AND ${qi(col)} <= CURRENT_DATE + 1)::bigint d30,
                                         COUNT(*) FILTER (WHERE ${qi(col)} >= CURRENT_DATE - 182 AND ${qi(col)} <= CURRENT_DATE + 1)::bigint d182
                                    FROM ${S} WHERE ${qi(col)} >= CURRENT_DATE - 182`)).rows[0];
        last30 = Number(g.d30);
        perMonth = Math.round(Number(g.d182) / 6);
      }
      const bytes = r.table_bytes + r.index_bytes;
      out.push({ table: r.name, rows, rows_exact: r.est_rows < EXACT_UNDER, table_bytes: r.table_bytes, index_bytes: r.index_bytes, total_bytes: bytes,
        partitioned: r.relkind === 'p', partitions: r.partitions, growth_column: col, rows_last_30_days: last30, avg_rows_per_month_6m: perMonth,
        ...assess(rows, bytes, perMonth || 0) });
    }
    const size = Number((await c.query(`SELECT COALESCE(SUM(pg_total_relation_size(c.oid)),0)::bigint b FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relkind IN ('r','m')`, [schema])).rows[0].b);
    await c.query('COMMIT');
    return { schema, total_bytes: size, table_count: tables.length, tables: out };
  } catch (e) {
    await c.query('ROLLBACK').catch(() => {});
    throw e;
  } finally { c.release(); }
}

const RANK = { ok: 0, watch: 1, partition: 2 };

// Cached for 10 minutes: the figures move slowly and the counts are not free.
let cache = null;
async function report(pool, { top = 10, refresh = false } = {}) {
  const key = `top${top}`;
  if (!refresh && cache && cache.key === key && Date.now() - cache.at < 10 * 60 * 1000) return { ...cache.data, cached: true };
  const farms = (await pool.query(`SELECT id, schema_name, organization_name, first_name, last_name, is_active FROM public.admins
                                    WHERE schema_name IS NOT NULL AND deleted_at IS NULL ORDER BY schema_name`)).rows;
  const results = [];
  for (const f of farms) { // sequential on purpose: keeps load on the shared server low
    try {
      const r = await farmReport(pool, f.schema_name, top);
      const worst = r.tables.reduce((m, x) => (RANK[x.level] > RANK[m] ? x.level : m), 'ok');
      results.push({ admin_id: f.id, farm: f.organization_name || `${f.first_name || ''} ${f.last_name || ''}`.trim(), is_active: f.is_active, level: worst, ...r });
    } catch (e) {
      results.push({ admin_id: f.id, farm: f.organization_name, schema: f.schema_name, level: 'error', error: e.message.slice(0, 200), tables: [] });
    }
  }
  results.sort((a, b) => (RANK[b.level] ?? 3) - (RANK[a.level] ?? 3) || (b.total_bytes || 0) - (a.total_bytes || 0));
  const db = (await pool.query(`SELECT current_database() name, pg_database_size(current_database())::bigint bytes`)).rows[0];
  const data = {
    generated_at: new Date().toISOString(),
    database: { name: db.name, bytes: Number(db.bytes) },
    thresholds: { rows: ROW_LIMIT, bytes: BYTE_LIMIT, watch_ratio: 0.5, watch_months: 12 },
    summary: { farms: results.length, partition: results.filter(r => r.level === 'partition').length, watch: results.filter(r => r.level === 'watch').length },
    farms: results,
  };
  cache = { key, at: Date.now(), data };
  return { ...data, cached: false };
}

module.exports = { report, assess, ROW_LIMIT, BYTE_LIMIT };
