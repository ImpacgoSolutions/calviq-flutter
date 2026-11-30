// D2 — trigram (pg_trgm) indexes for the list searches (PERFORMANCE_AUDIT.md P2-7).
//
// The API searches with `col::text ILIKE '%term%'` (utils/pagination.js addSearch),
// which a B-tree index cannot serve. A GIN trigram index on the same expression
// lets PostgreSQL answer it with an index scan (measured: 100k treatments,
// 74.6 ms → 0.6 ms). Terms shorter than 3 characters still scan, as before.
//
// Switch: SEARCH_TRGM=on AND the pg_trgm extension installed in the database
// (created by migrations/2026-11-27_search_trgm.js). Otherwise nothing happens.

const INDEXES = {
  treatments: ['cow_tag', 'calf_tag', 'medication_name', 'diagnosis', 'treatment_type', 'vet_name'],
  vaccinations: ['vaccine_name', 'disease', 'vaccine_type', 'batch_number', 'administrator'],
  issues_reports: ['cow_tag', 'calf_tag', 'issue_type', 'issue_name', 'description'],
  vet_visits: ['vet_name', 'purpose', 'notes', 'prescription_text'],
};
const qi = s => '"' + String(s).replace(/"/g, '""') + '"';
const name = (t, c) => `idx_trgm_${t}_${c}`.slice(0, 63);
const enabled = () => String(process.env.SEARCH_TRGM || '').toLowerCase() === 'on';

async function extensionSchema(client) {
  const r = await client.query(`SELECT extnamespace::regnamespace::text AS s FROM pg_extension WHERE extname = 'pg_trgm'`);
  return r.rows[0]?.s || null;
}

// Must run OUTSIDE a transaction (CREATE INDEX CONCURRENTLY: no write blocking).
async function ensure(client, schema) {
  const ext = await extensionSchema(client);
  if (!ext) return { schema, action: 'pg_trgm not installed (skipped)' };
  let created = 0;
  for (const [table, cols] of Object.entries(INDEXES)) {
    const t = await client.query(`SELECT 1 FROM pg_tables WHERE schemaname = $1 AND tablename = $2`, [schema, table]);
    if (!t.rows.length) continue;
    const have = new Set((await client.query(`SELECT column_name FROM information_schema.columns WHERE table_schema = $1 AND table_name = $2`, [schema, table])).rows.map(r => r.column_name));
    for (const col of cols) {
      if (!have.has(col)) continue;
      const idx = name(table, col);
      // an interrupted CONCURRENTLY build leaves an INVALID index: drop and rebuild it
      const st = await client.query(`SELECT i.indisvalid FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relname = $2`, [schema, idx]);
      if (st.rows.length && st.rows[0].indisvalid) continue;
      if (st.rows.length) await client.query(`DROP INDEX CONCURRENTLY IF EXISTS ${qi(schema)}.${qi(idx)}`);
      await client.query(`CREATE INDEX CONCURRENTLY IF NOT EXISTS ${qi(idx)} ON ${qi(schema)}.${qi(table)} USING gin ((${qi(col)}::text) ${qi(ext)}.gin_trgm_ops)`);
      created++;
    }
  }
  return { schema, action: created ? 'created' : 'present', created };
}

async function drop(client, schema) {
  let dropped = 0;
  for (const [table, cols] of Object.entries(INDEXES)) for (const col of cols) {
    const r = await client.query(`SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relname = $2`, [schema, name(table, col)]);
    if (r.rows.length) { await client.query(`DROP INDEX CONCURRENTLY IF EXISTS ${qi(schema)}.${qi(name(table, col))}`); dropped++; }
  }
  return { schema, action: 'dropped', dropped };
}

async function status(client, schema) {
  const r = await client.query(`SELECT c.relname, i.indisvalid, pg_relation_size(c.oid) AS bytes FROM pg_class c JOIN pg_index i ON i.indexrelid = c.oid
                                JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relname LIKE 'idx\\_trgm\\_%' ORDER BY 1`, [schema]);
  return { schema, indexes: r.rows.length, invalid: r.rows.filter(x => !x.indisvalid).length, bytes: r.rows.reduce((s, x) => s + Number(x.bytes), 0) };
}

module.exports = { enabled, ensure, drop, status, INDEXES };
