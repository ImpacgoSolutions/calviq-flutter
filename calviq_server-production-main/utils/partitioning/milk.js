// Yearly RANGE partitioning of <farm schema>.milk_production_entries
// (PARTITIONING_AUDIT.md; approved 2026-11-27). Per farm schema, idempotent,
// all-or-nothing (one transaction), safe under concurrent calls (advisory lock).
//
// Why yearly: the benchmark (PARTITIONING_REPORT.md) showed that queries
// without a date filter (by id, one cow's history, cursor pages) touch every
// partition; farms hold one herd's data, so few large partitions keep that
// overhead low while date-range reports still prune by year.
//
// Layout after conversion:
//   milk_production_entries            PARTITIONED BY RANGE (entry_date), PK (id, entry_date)
//   milk_production_entries_yYYYY      one per year (history .. next year)
//   milk_production_entries_default    catches anything outside the yearly ranges
//   milk_production_entries_unpartitioned_bak   the original table, kept for rollback
//
// The API needs no changes: same table name, columns, defaults, generated
// column, NOT NULLs, FK to cows (ON DELETE CASCADE) and the same two indexes.

const T = 'milk_production_entries';
const milkSummary = require('../milkSummary');
const BAK = `${T}_unpartitioned_bak`;
const INDEXES = [
  ['idx_ks_milk_admin_date', '(admin_id, entry_date DESC, id DESC)'],
  ['idx_ks_milk_cow_date', '(cow_id, entry_date DESC, id DESC)'],
];
const qi = s => '"' + String(s).replace(/"/g, '""') + '"';

async function kind(client, schema, table) {
  const r = await client.query(`SELECT c.relkind FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relname = $2`, [schema, table]);
  return r.rows[0]?.relkind || null; // 'r' table, 'p' partitioned, null missing
}

// Every non-generated column the table actually has (so no column is ever dropped
// in a copy, whatever migrations a farm schema has received).
async function copyColumns(client, schema, table) {
  const r = await client.query(`SELECT column_name FROM information_schema.columns WHERE table_schema = $1 AND table_name = $2 AND is_generated = 'NEVER' ORDER BY ordinal_position`, [schema, table]);
  return r.rows.map(x => x.column_name);
}

async function yearPartitionExists(client, schema, year) {
  return !!(await kind(client, schema, `${T}_y${year}`));
}

// Create the yearly partition; rows already sitting in DEFAULT for that year are moved into it.
async function ensureYear(client, schema, year) {
  if (await yearPartitionExists(client, schema, year)) return false;
  const S = qi(schema), from = `${year}-01-01`, to = `${year + 1}-01-01`, part = qi(`${T}_y${year}`);
  // (no .catch here: a failed statement would abort the surrounding transaction)
  const inDefault = (await kind(client, schema, T + '_default'))
    ? (await client.query(`SELECT COUNT(*)::int n FROM ${S}.${qi(T + '_default')} WHERE entry_date >= $1 AND entry_date < $2`, [from, to])).rows[0].n : 0;
  if (!inDefault) {
    await client.query(`CREATE TABLE ${S}.${part} PARTITION OF ${S}.${qi(T)} FOR VALUES FROM ('${from}') TO ('${to}')`);
  } else {
    const cols = (await copyColumns(client, schema, T)).map(qi).join(', ');
    await client.query(`CREATE TABLE ${S}.${part} (LIKE ${S}.${qi(T)} INCLUDING DEFAULTS INCLUDING GENERATED)`);
    await client.query(`INSERT INTO ${S}.${part} (${cols}) SELECT ${cols} FROM ${S}.${qi(T + '_default')} WHERE entry_date >= $1 AND entry_date < $2`, [from, to]);
    await client.query(`DELETE FROM ${S}.${qi(T + '_default')} WHERE entry_date >= $1 AND entry_date < $2`, [from, to]);
    await client.query(`ALTER TABLE ${S}.${qi(T)} ATTACH PARTITION ${S}.${part} FOR VALUES FROM ('${from}') TO ('${to}')`);
    // the DELETE above fired the daily-summary trigger for rows that still exist: recompute that range
    await milkSummary.rebuildRange(client, schema, from, to);
  }
  return true;
}

// Keep a partition for the current and next year (called on every provisioning run).
async function ensureFuturePartitions(client, schema, now = new Date()) {
  const y = now.getUTCFullYear();
  let created = 0;
  for (const year of [y, y + 1]) if (await ensureYear(client, schema, year)) created++;
  return created;
}

async function convert(client, schema) {
  const S = qi(schema);
  await client.query('BEGIN');
  try {
    await client.query(`SELECT pg_advisory_xact_lock(hashtext($1))`, [`calviq:partition:${schema}:${T}`]);
    const k = await kind(client, schema, T);
    if (k === 'p') { const n = await ensureFuturePartitions(client, schema); await client.query('COMMIT'); return { schema, action: 'already partitioned', partitionsCreated: n }; }
    if (k !== 'r') { await client.query('ROLLBACK'); return { schema, action: 'table missing (skipped)' }; }
    if (await kind(client, schema, BAK)) throw new Error(`${BAK} already exists — resolve manually before converting`);
    await client.query(`LOCK TABLE ${S}.${qi(T)} IN ACCESS EXCLUSIVE MODE`);

    const before = (await client.query(`SELECT COUNT(*)::int n, MIN(entry_date) a FROM ${S}.${qi(T)}`)).rows[0];
    const cols = await copyColumns(client, schema, T);

    // 1. keep the original as backup (rename it and its PK/index names so the new ones can use them)
    await client.query(`ALTER TABLE ${S}.${qi(T)} RENAME TO ${qi(BAK)}`);
    const idx = await client.query(`SELECT indexname FROM pg_indexes WHERE schemaname = $1 AND tablename = $2`, [schema, BAK]);
    for (const { indexname } of idx.rows) {
      const con = await client.query(`SELECT conname FROM pg_constraint WHERE conrelid = ($1::text)::regclass AND conname = $2`, [`${S}.${qi(BAK)}`, indexname]);
      if (con.rows.length) await client.query(`ALTER TABLE ${S}.${qi(BAK)} RENAME CONSTRAINT ${qi(indexname)} TO ${qi(indexname + '_bak')}`);
      else await client.query(`ALTER INDEX ${S}.${qi(indexname)} RENAME TO ${qi(indexname + '_bak')}`);
    }
    const fks = await client.query(`SELECT conname FROM pg_constraint WHERE conrelid = ($1::text)::regclass AND contype = 'f'`, [`${S}.${qi(BAK)}`]);
    for (const { conname } of fks.rows) await client.query(`ALTER TABLE ${S}.${qi(BAK)} RENAME CONSTRAINT ${qi(conname)} TO ${qi(conname + '_bak')}`);

    // 2. partitioned table with the same columns, defaults, generated column and NOT NULLs
    await client.query(`CREATE TABLE ${S}.${qi(T)} (LIKE ${S}.${qi(BAK)} INCLUDING DEFAULTS INCLUDING GENERATED INCLUDING STORAGE INCLUDING COMMENTS) PARTITION BY RANGE (entry_date)`);
    await client.query(`ALTER TABLE ${S}.${qi(T)} ADD CONSTRAINT ${qi(T + '_pkey')} PRIMARY KEY (id, entry_date)`);
    await client.query(`ALTER TABLE ${S}.${qi(T)} ADD CONSTRAINT ${qi(T + '_cow_id_fkey')} FOREIGN KEY (cow_id) REFERENCES ${S}.cows(id) ON DELETE CASCADE`);

    // 3. yearly partitions from the oldest record (or this year) to next year, plus DEFAULT
    const thisYear = new Date().getUTCFullYear();
    const firstYear = before.a ? Math.min(new Date(before.a).getUTCFullYear(), thisYear) : thisYear;
    await client.query(`CREATE TABLE ${S}.${qi(T + '_default')} PARTITION OF ${S}.${qi(T)} DEFAULT`);
    for (let y = firstYear; y <= thisYear + 1; y++) await ensureYear(client, schema, y);

    // 4. copy rows, then indexes (built once, after the bulk load)
    const c = cols.map(qi).join(', ');
    await client.query(`INSERT INTO ${S}.${qi(T)} (${c}) SELECT ${c} FROM ${S}.${qi(BAK)}`);
    for (const [name, def] of INDEXES) await client.query(`CREATE INDEX ${qi(name)} ON ${S}.${qi(T)} ${def}`);

    // 5. verify before committing
    const after = (await client.query(`SELECT COUNT(*)::int n FROM ${S}.${qi(T)}`)).rows[0].n;
    if (after !== before.n) throw new Error(`row count mismatch ${before.n} → ${after}`);
    const sum = async t => (await client.query(`SELECT COALESCE(SUM(COALESCE(morning_milk,0)+COALESCE(midday_milk,0)+COALESCE(evening_milk,0)),0)::text s FROM ${S}.${qi(t)}`)).rows[0].s;
    if (await sum(T) !== await sum(BAK)) throw new Error('milk total mismatch after copy');
    await client.query(`ANALYZE ${S}.${qi(T)}`);
    // Daily milk summary (D1): the triggers stay on the renamed backup — move them to the new table and rebuild
    if (await milkSummary.hasSummary(client, schema)) {
      await milkSummary.dropTriggers(client, schema, BAK);
      await milkSummary.buildInTx(client, schema);
    }
    await client.query('COMMIT');
    return { schema, action: 'converted', rows: after, partitions: (await status(client, schema)).partitions };
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    throw e;
  }
}

// Undo: copy the CURRENT data (including rows written since conversion) back
// into the original table and put it back in place. All-or-nothing.
async function rollback(client, schema) {
  const S = qi(schema);
  await client.query('BEGIN');
  try {
    await client.query(`SELECT pg_advisory_xact_lock(hashtext($1))`, [`calviq:partition:${schema}:${T}`]);
    if (await kind(client, schema, T) !== 'p') { await client.query('ROLLBACK'); return { schema, action: 'not partitioned (nothing to roll back)' }; }
    if (await kind(client, schema, BAK) !== 'r') throw new Error(`${BAK} not found — cannot roll back automatically`);
    await client.query(`LOCK TABLE ${S}.${qi(T)} IN ACCESS EXCLUSIVE MODE`);
    const cols = (await copyColumns(client, schema, BAK)).map(qi).join(', ');
    await milkSummary.dropTriggers(client, schema, BAK); // no double counting while copying back
    await client.query(`TRUNCATE ${S}.${qi(BAK)}`);
    await client.query(`INSERT INTO ${S}.${qi(BAK)} (${cols}) SELECT ${cols} FROM ${S}.${qi(T)}`);
    const n = (await client.query(`SELECT COUNT(*)::int n FROM ${S}.${qi(BAK)}`)).rows[0].n;
    await client.query(`DROP TABLE ${S}.${qi(T)} CASCADE`); // drops its partitions
    await client.query(`ALTER TABLE ${S}.${qi(BAK)} RENAME TO ${qi(T)}`);
    const idx = await client.query(`SELECT indexname FROM pg_indexes WHERE schemaname = $1 AND tablename = $2 AND indexname LIKE '%\\_bak'`, [schema, T]);
    for (const { indexname } of idx.rows) {
      const orig = indexname.replace(/_bak$/, '');
      const con = await client.query(`SELECT conname FROM pg_constraint WHERE conrelid = ($1::text)::regclass AND conname = $2`, [`${S}.${qi(T)}`, indexname]);
      if (con.rows.length) await client.query(`ALTER TABLE ${S}.${qi(T)} RENAME CONSTRAINT ${qi(indexname)} TO ${qi(orig)}`);
      else await client.query(`ALTER INDEX ${S}.${qi(indexname)} RENAME TO ${qi(orig)}`);
    }
    const fks = await client.query(`SELECT conname FROM pg_constraint WHERE conrelid = ($1::text)::regclass AND contype = 'f' AND conname LIKE '%\\_bak'`, [`${S}.${qi(T)}`]);
    for (const { conname } of fks.rows) await client.query(`ALTER TABLE ${S}.${qi(T)} RENAME CONSTRAINT ${qi(conname)} TO ${qi(conname.replace(/_bak$/, ''))}`);
    if (await milkSummary.hasSummary(client, schema)) await milkSummary.buildInTx(client, schema); // trigger went with the dropped table
    await client.query('COMMIT');
    return { schema, action: 'rolled back', rows: n };
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    throw e;
  }
}

// After a successful conversion has been verified in use, the backup can be dropped.
async function dropBackup(client, schema) {
  if (await kind(client, schema, T) !== 'p') throw new Error('table is not partitioned — refusing to drop the backup');
  if (!(await kind(client, schema, BAK))) return { schema, action: 'no backup' };
  await client.query(`DROP TABLE ${qi(schema)}.${qi(BAK)}`);
  return { schema, action: 'backup dropped' };
}

async function status(client, schema) {
  const k = await kind(client, schema, T);
  const parts = k === 'p' ? (await client.query(
    `SELECT c.relname AS name, pg_get_expr(c.relpartbound, c.oid) AS bound, c.reltuples::bigint AS est_rows, pg_total_relation_size(c.oid) AS bytes
       FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid WHERE i.inhparent = ($1::text)::regclass ORDER BY c.relname`, [`${qi(schema)}.${qi(T)}`])).rows : [];
  return { schema, partitioned: k === 'p', exists: !!k, backup: !!(await kind(client, schema, BAK)), partitions: parts.map(p => ({ ...p, est_rows: Number(p.est_rows), bytes: Number(p.bytes) })) };
}

module.exports = { convert, rollback, dropBackup, ensureFuturePartitions, status, TABLE: T, BACKUP: BAK };
