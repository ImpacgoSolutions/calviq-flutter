// D1 — per-farm daily milk summary (PERFORMANCE_AUDIT.md P1-5, approved 2026-11-27).
//
// <farm>.milk_daily_summary holds, per (admin_id, entry_date), exactly the sums
// and counts the daily milk statistics need. A row trigger on
// milk_production_entries keeps it up to date INSIDE the writing transaction,
// so it is never stale. Day-level endpoints then read 1 row per day instead of
// aggregating every cow's entry.
//
// <farm>.milk_month_summary (docs/REPORT_QUERY_OPTIMIZATION.md §6) holds the exact
// number of DISTINCT cows with entries per (admin_id, month); the milk report reads
// it instead of a distinct count over every entry of the month.
//
// Two kinds of triggers:
//  • ROW trigger (trg_milk_daily_summary): per entry, locks the month row, then
//    adds/subtracts the day's sums and rows_n (locking the day row). Fixed lock
//    order month → day: writers of one farm and month queue, never deadlock.
//  • STATEMENT triggers (trg_milk_summary_cows_ins/upd/del, with transition tables):
//    once per statement, for every (cow, day) and (cow, month) the statement touched,
//    compare the cow's entry count after the statement with the count before it
//    (after − inserted + deleted). 0 → >0 adds the cow, >0 → 0 removes it.
//    Counting per statement is what keeps cow_count exact when ONE statement writes
//    several entries of the same cow (e.g. deleting a cow cascades to all its milk
//    entries): a per-row "is there another entry?" check sees the other rows of the
//    same statement already gone and would subtract the cow once per entry.
//    The statement triggers run after the row triggers, i.e. after this transaction
//    holds the month/day row locks; concurrent writers of the same month/day wait on
//    those locks, and READ COMMITTED gives the count a fresh snapshot.
//
// Switch: MILK_SUMMARY=on (off by default — deploying the code changes nothing).
// Endpoints use the summary only for schemas where ensure() succeeded in this
// process (`ready(schema)`); otherwise they run their original raw queries.

const T = 'milk_production_entries';
const S_TABLE = 'milk_daily_summary';
const M_TABLE = 'milk_month_summary';
const TRIGGER = 'trg_milk_daily_summary';
const STMT_TRIGGERS = [
  ['trg_milk_summary_cows_ins', 'INSERT', 'REFERENCING NEW TABLE AS new_rows'],
  ['trg_milk_summary_cows_upd', 'UPDATE', 'REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows'],
  ['trg_milk_summary_cows_del', 'DELETE', 'REFERENCING OLD TABLE AS old_rows'],
];
const ALL_TRIGGERS = [TRIGGER, ...STMT_TRIGGERS.map(t => t[0])];
const qi = s => '"' + String(s).replace(/"/g, '""') + '"';
const readySchemas = new Set();

const enabled = () => String(process.env.MILK_SUMMARY || '').toLowerCase() === 'on';
const ready = schema => enabled() && readySchemas.has(schema);

const AGG_SELECT = `admin_id, entry_date, COUNT(*)::int, COUNT(DISTINCT cow_id)::int,
  SUM(COALESCE(morning_milk,0)), SUM(COALESCE(midday_milk,0)), SUM(COALESCE(evening_milk,0)),
  SUM(COALESCE(scc,0)), COUNT(NULLIF(scc,0))::int,
  SUM(COALESCE(fat_pct,0)), COUNT(fat_pct)::int, SUM(COALESCE(protein_pct,0)), COUNT(protein_pct)::int`;
const COLS = `admin_id, entry_date, rows_n, cow_count, morning_sum, midday_sum, evening_sum,
  scc_sum, scc_nz_n, fat_sum, fat_n, protein_sum, protein_n`;

function ddl(schema) {
  const S = qi(schema);
  return [
    `CREATE TABLE IF NOT EXISTS ${S}.${S_TABLE} (
       admin_id uuid NOT NULL, entry_date date NOT NULL,
       rows_n int NOT NULL DEFAULT 0, cow_count int NOT NULL DEFAULT 0,
       morning_sum numeric NOT NULL DEFAULT 0, midday_sum numeric NOT NULL DEFAULT 0, evening_sum numeric NOT NULL DEFAULT 0,
       scc_sum numeric NOT NULL DEFAULT 0, scc_nz_n int NOT NULL DEFAULT 0,
       fat_sum numeric NOT NULL DEFAULT 0, fat_n int NOT NULL DEFAULT 0,
       protein_sum numeric NOT NULL DEFAULT 0, protein_n int NOT NULL DEFAULT 0,
       PRIMARY KEY (admin_id, entry_date))`,
    `CREATE OR REPLACE FUNCTION ${S}.milk_daily_summary_delta(
       p_admin uuid, p_date date, p_cow uuid, p_id uuid, p_sign int,
       p_m numeric, p_md numeric, p_e numeric, p_scc numeric, p_fat numeric, p_prot numeric)
     RETURNS void LANGUAGE plpgsql SET search_path = ${S}, public AS $f$
     BEGIN
       IF p_admin IS NULL OR p_date IS NULL THEN RETURN; END IF;
       INSERT INTO ${S_TABLE} AS s (admin_id, entry_date, rows_n, morning_sum, midday_sum, evening_sum,
                                    scc_sum, scc_nz_n, fat_sum, fat_n, protein_sum, protein_n)
       VALUES (p_admin, p_date, p_sign, p_sign * COALESCE(p_m,0), p_sign * COALESCE(p_md,0), p_sign * COALESCE(p_e,0),
               p_sign * COALESCE(p_scc,0), p_sign * (CASE WHEN p_scc IS NOT NULL AND p_scc <> 0 THEN 1 ELSE 0 END),
               p_sign * COALESCE(p_fat,0), p_sign * (CASE WHEN p_fat IS NOT NULL THEN 1 ELSE 0 END),
               p_sign * COALESCE(p_prot,0), p_sign * (CASE WHEN p_prot IS NOT NULL THEN 1 ELSE 0 END))
       ON CONFLICT (admin_id, entry_date) DO UPDATE SET
         rows_n = s.rows_n + EXCLUDED.rows_n,
         morning_sum = s.morning_sum + EXCLUDED.morning_sum, midday_sum = s.midday_sum + EXCLUDED.midday_sum,
         evening_sum = s.evening_sum + EXCLUDED.evening_sum, scc_sum = s.scc_sum + EXCLUDED.scc_sum,
         scc_nz_n = s.scc_nz_n + EXCLUDED.scc_nz_n, fat_sum = s.fat_sum + EXCLUDED.fat_sum, fat_n = s.fat_n + EXCLUDED.fat_n,
         protein_sum = s.protein_sum + EXCLUDED.protein_sum, protein_n = s.protein_n + EXCLUDED.protein_n;
       -- cow_count is maintained per statement (milk_summary_cows_apply), not here
     END $f$`,
    `CREATE TABLE IF NOT EXISTS ${S}.${M_TABLE} (
       admin_id uuid NOT NULL, month date NOT NULL, cow_count int NOT NULL DEFAULT 0,
       PRIMARY KEY (admin_id, month))`,
    // lock the month row (created on first use) without writing a new row version
    `CREATE OR REPLACE FUNCTION ${S}.milk_month_summary_lock(p_admin uuid, p_date date)
     RETURNS void LANGUAGE plpgsql SET search_path = ${S}, public AS $f$
     DECLARE m date;
     BEGIN
       IF p_admin IS NULL OR p_date IS NULL THEN RETURN; END IF;
       m := date_trunc('month', p_date)::date;
       INSERT INTO ${M_TABLE} (admin_id, month) VALUES (p_admin, m) ON CONFLICT (admin_id, month) DO NOTHING;
       PERFORM 1 FROM ${M_TABLE} WHERE admin_id = p_admin AND month = m FOR UPDATE;
     END $f$`,
    `CREATE OR REPLACE FUNCTION ${S}.milk_daily_summary_apply() RETURNS trigger
     LANGUAGE plpgsql SET search_path = ${S}, public AS $f$
     BEGIN
       -- month row before day row (fixed lock order, see header)
       IF TG_OP IN ('UPDATE','DELETE') THEN
         PERFORM milk_month_summary_lock(OLD.admin_id, OLD.entry_date);
         PERFORM milk_daily_summary_delta(OLD.admin_id, OLD.entry_date, OLD.cow_id, OLD.id, -1,
           OLD.morning_milk, OLD.midday_milk, OLD.evening_milk, OLD.scc, OLD.fat_pct, OLD.protein_pct);
       END IF;
       IF TG_OP IN ('UPDATE','INSERT') THEN
         PERFORM milk_month_summary_lock(NEW.admin_id, NEW.entry_date);
         PERFORM milk_daily_summary_delta(NEW.admin_id, NEW.entry_date, NEW.cow_id, NEW.id, 1,
           NEW.morning_milk, NEW.midday_milk, NEW.evening_milk, NEW.scc, NEW.fat_pct, NEW.protein_pct);
       END IF;
       RETURN NULL;
     END $f$`,
    // Distinct-cow counts for one statement's changes: dn = +1 per new row, −1 per old row.
    // For each touched (cow, day) / (cow, month): after = entries now, before = after − net.
    `CREATE OR REPLACE FUNCTION ${S}.milk_summary_cows_apply(p_admin uuid[], p_cow uuid[], p_date date[], p_dn int[])
     RETURNS void LANGUAGE plpgsql SET search_path = ${S}, public AS $f$
     BEGIN
       WITH ch AS (SELECT * FROM unnest(p_admin, p_cow, p_date, p_dn) AS t(admin_id, cow_id, entry_date, dn)
                   WHERE admin_id IS NOT NULL AND cow_id IS NOT NULL AND entry_date IS NOT NULL),
            g  AS (SELECT admin_id, cow_id, entry_date AS k, SUM(dn) AS net FROM ch GROUP BY 1, 2, 3 HAVING SUM(dn) <> 0),
            a  AS (SELECT g.*, (SELECT COUNT(*) FROM ${T} m WHERE m.cow_id = g.cow_id AND m.entry_date = g.k AND m.admin_id = g.admin_id) AS after_n FROM g),
            d  AS (SELECT admin_id, k, SUM(CASE WHEN after_n > 0 AND after_n - net = 0 THEN 1
                                              WHEN after_n = 0 AND after_n - net > 0 THEN -1 ELSE 0 END)::int AS delta
                   FROM a GROUP BY 1, 2)
       UPDATE ${S_TABLE} s SET cow_count = s.cow_count + d.delta FROM d
        WHERE s.admin_id = d.admin_id AND s.entry_date = d.k AND d.delta <> 0;
       WITH ch AS (SELECT * FROM unnest(p_admin, p_cow, p_date, p_dn) AS t(admin_id, cow_id, entry_date, dn)
                   WHERE admin_id IS NOT NULL AND cow_id IS NOT NULL AND entry_date IS NOT NULL),
            g  AS (SELECT admin_id, cow_id, date_trunc('month', entry_date)::date AS k, SUM(dn) AS net FROM ch GROUP BY 1, 2, 3 HAVING SUM(dn) <> 0),
            a  AS (SELECT g.*, (SELECT COUNT(*) FROM ${T} m WHERE m.cow_id = g.cow_id AND m.admin_id = g.admin_id
                                  AND m.entry_date >= g.k AND m.entry_date < (g.k + interval '1 month')::date) AS after_n FROM g),
            d  AS (SELECT admin_id, k, SUM(CASE WHEN after_n > 0 AND after_n - net = 0 THEN 1
                                              WHEN after_n = 0 AND after_n - net > 0 THEN -1 ELSE 0 END)::int AS delta
                   FROM a GROUP BY 1, 2)
       UPDATE ${M_TABLE} s SET cow_count = s.cow_count + d.delta FROM d
        WHERE s.admin_id = d.admin_id AND s.month = d.k AND d.delta <> 0;
     END $f$`,
    // One function for the three statement triggers (each defines only its own transition tables;
    // PL/pgSQL resolves a query only when its branch runs).
    `CREATE OR REPLACE FUNCTION ${S}.milk_summary_cows_stmt() RETURNS trigger
     LANGUAGE plpgsql SET search_path = ${S}, public AS $f$
     BEGIN
       IF TG_OP = 'INSERT' THEN
         PERFORM milk_summary_cows_apply(array_agg(admin_id), array_agg(cow_id), array_agg(entry_date), array_agg(1)) FROM new_rows;
       ELSIF TG_OP = 'DELETE' THEN
         PERFORM milk_summary_cows_apply(array_agg(admin_id), array_agg(cow_id), array_agg(entry_date), array_agg(-1)) FROM old_rows;
       ELSE
         PERFORM milk_summary_cows_apply(array_agg(admin_id), array_agg(cow_id), array_agg(entry_date), array_agg(dn))
           FROM (SELECT admin_id, cow_id, entry_date, 1 AS dn FROM new_rows
                 UNION ALL SELECT admin_id, cow_id, entry_date, -1 FROM old_rows) x;
       END IF;
       RETURN NULL;
     END $f$`,
  ];
}

// Drops the row trigger and the statement triggers from `table` (default: the milk table).
async function dropTriggers(client, schema, table = T) {
  for (const name of ALL_TRIGGERS) await client.query(`DROP TRIGGER IF EXISTS ${qi(name)} ON ${qi(schema)}.${qi(table)}`);
}
async function createTriggers(client, schema) {
  const S = qi(schema);
  await client.query(`CREATE TRIGGER ${TRIGGER} AFTER INSERT OR UPDATE OR DELETE ON ${S}.${T}
                      FOR EACH ROW EXECUTE FUNCTION ${S}.milk_daily_summary_apply()`);
  for (const [name, ev, ref] of STMT_TRIGGERS) {
    await client.query(`CREATE TRIGGER ${name} AFTER ${ev} ON ${S}.${T} ${ref}
                        FOR EACH STATEMENT EXECUTE FUNCTION ${S}.milk_summary_cows_stmt()`);
  }
}

// Raw distinct-cow count per (admin_id, month) — used to build, rebuild and verify.
const MONTH_AGG = `SELECT admin_id, date_trunc('month', entry_date)::date AS month, COUNT(DISTINCT cow_id)::int AS cow_count
                   FROM %T% WHERE cow_id IS NOT NULL AND admin_id IS NOT NULL AND entry_date IS NOT NULL %W%
                   GROUP BY 1, 2`;
const monthAgg = (S, where = '') => MONTH_AGG.replace('%T%', `${S}.${T}`).replace('%W%', where);

async function exists(client, schema, rel) {
  return !!(await client.query(`SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = $1 AND c.relname = $2`, [schema, rel])).rows.length;
}
async function triggerOn(client, schema, table = T) {
  return !!(await client.query(
    `SELECT 1 FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = $1 AND c.relname = $2 AND t.tgname = $3 AND NOT t.tgisinternal`, [schema, table, TRIGGER])).rows.length;
}
// The row trigger AND all statement triggers are attached (current trigger set).
async function triggersComplete(client, schema, table = T) {
  const r = await client.query(
    `SELECT COUNT(DISTINCT t.tgname)::int AS n FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = $1 AND c.relname = $2 AND t.tgname = ANY($3) AND NOT t.tgisinternal`, [schema, table, ALL_TRIGGERS]);
  return r.rows[0].n === ALL_TRIGGERS.length;
}

// Recompute the summary for [from, to) from the raw table (used after row moves
// that bypass or double-fire the trigger, e.g. partition maintenance).
async function rebuildRange(client, schema, from, to) {
  if (!(await exists(client, schema, S_TABLE))) return;
  const S = qi(schema);
  await client.query(`DELETE FROM ${S}.${S_TABLE} WHERE entry_date >= $1 AND entry_date < $2`, [from, to]);
  await client.query(`INSERT INTO ${S}.${S_TABLE} (${COLS}) SELECT ${AGG_SELECT} FROM ${S}.${T}
                      WHERE entry_date >= $1 AND entry_date < $2 GROUP BY admin_id, entry_date`, [from, to]);
  // month counts are per whole month: recompute every month that overlaps [from, to)
  if (await exists(client, schema, M_TABLE)) {
    const range = `date_trunc('month', $1::date)::date AND entry_date < (date_trunc('month', ($2::date - 1)) + interval '1 month')::date`;
    await client.query(`DELETE FROM ${S}.${M_TABLE} WHERE month >= date_trunc('month', $1::date)::date
                          AND month < (date_trunc('month', ($2::date - 1)) + interval '1 month')::date`, [from, to]);
    await client.query(`INSERT INTO ${S}.${M_TABLE} (admin_id, month, cow_count) ${monthAgg(S, `AND entry_date >= ${range}`)}`, [from, to]);
  }
}

// Inside an open transaction that already blocks writes to the milk table:
// (re)create functions, attach the trigger to the CURRENT milk table and
// rebuild the summary from scratch. Used by ensure() and by partitioning
// convert/rollback (which replace the milk table).
async function buildInTx(client, schema) {
  const S = qi(schema);
  for (const sql of ddl(schema)) await client.query(sql);
  await dropTriggers(client, schema);
  await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_month_summary_delta(uuid, date, uuid, uuid, int)`); // pre-release version
  await client.query(`TRUNCATE ${S}.${S_TABLE}`);
  const ins = await client.query(`INSERT INTO ${S}.${S_TABLE} (${COLS}) SELECT ${AGG_SELECT} FROM ${S}.${T} GROUP BY admin_id, entry_date`);
  await client.query(`TRUNCATE ${S}.${M_TABLE}`);
  await client.query(`INSERT INTO ${S}.${M_TABLE} (admin_id, month, cow_count) ${monthAgg(S)}`);
  await createTriggers(client, schema);
  return ins.rowCount;
}

// True when this schema has a summary table (i.e. D1 was enabled for it once).
const hasSummary = (client, schema) => exists(client, schema, S_TABLE);

// Idempotent. Builds table + functions + trigger and backfills when the trigger
// is missing (first run, or after the milk table was replaced by partitioning
// convert/rollback). Writes to the milk table wait for the few ms this takes.
async function ensure(client, schema) {
  const S = qi(schema);
  await client.query('BEGIN');
  try {
    await client.query(`SELECT pg_advisory_xact_lock(hashtext($1))`, [`calviq:partition:${schema}:${T}`]); // same lock as partitioning
    if (!(await exists(client, schema, T))) { await client.query('ROLLBACK'); return { schema, action: 'no milk table' }; }
    // ready only with the month table and the full trigger set: schemas built before
    // they existed are rebuilt once (exact backfill from the raw table)
    if ((await exists(client, schema, S_TABLE)) && (await exists(client, schema, M_TABLE)) && (await triggersComplete(client, schema))) {
      await client.query('COMMIT'); readySchemas.add(schema); return { schema, action: 'ready' };
    }
    await client.query(`LOCK TABLE ${S}.${T} IN SHARE ROW EXCLUSIVE MODE`); // blocks writes, not reads
    const days = await buildInTx(client, schema);
    await client.query('COMMIT');
    readySchemas.add(schema);
    return { schema, action: 'built', days };
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    readySchemas.delete(schema);
    throw e;
  }
}

// Removes trigger, functions and table (rollback of D1). Endpoints fall back to raw queries.
async function drop(client, schema) {
  const S = qi(schema);
  readySchemas.delete(schema);
  await client.query('BEGIN');
  try {
    if (await exists(client, schema, T)) await dropTriggers(client, schema);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_daily_summary_apply()`);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_summary_cows_stmt()`);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_summary_cows_apply(uuid[], uuid[], date[], int[])`);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_daily_summary_delta(uuid, date, uuid, uuid, int, numeric, numeric, numeric, numeric, numeric, numeric)`);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_month_summary_lock(uuid, date)`);
    await client.query(`DROP FUNCTION IF EXISTS ${S}.milk_month_summary_delta(uuid, date, uuid, uuid, int)`); // pre-release version
    await client.query(`DROP TABLE IF EXISTS ${S}.${S_TABLE}`);
    await client.query(`DROP TABLE IF EXISTS ${S}.${M_TABLE}`);
    await client.query('COMMIT');
    return { schema, action: 'dropped' };
  } catch (e) { await client.query('ROLLBACK').catch(() => {}); throw e; }
}

// Compares every summary row with a fresh aggregate of the raw table.
async function verify(client, schema) {
  const S = qi(schema);
  if (!(await exists(client, schema, S_TABLE))) return { schema, ok: false, reason: 'no summary table' };
  const r = await client.query(`
    WITH raw AS (SELECT ${AGG_SELECT.replace(/COUNT\(\*\)::int, COUNT\(DISTINCT cow_id\)::int/, 'COUNT(*)::int AS rows_n, COUNT(DISTINCT cow_id)::int AS cow_count')} FROM ${S}.${T} GROUP BY admin_id, entry_date),
         raw2 AS (SELECT * FROM raw),
         sm AS (SELECT ${COLS} FROM ${S}.${S_TABLE} WHERE rows_n <> 0 OR cow_count <> 0)
    SELECT
      (SELECT COUNT(*) FROM (SELECT * FROM raw2 EXCEPT SELECT * FROM sm) a)::int AS missing_or_different,
      (SELECT COUNT(*) FROM (SELECT * FROM sm EXCEPT SELECT * FROM raw2) b)::int AS extra_or_different,
      (SELECT COUNT(*) FROM sm)::int AS days`);
  const x = r.rows[0];
  let months = { months_missing_or_different: null, months_extra_or_different: null };
  if (await exists(client, schema, M_TABLE)) {
    months = (await client.query(`
      WITH raw AS (${monthAgg(S)}),
           sm AS (SELECT admin_id, month, cow_count FROM ${S}.${M_TABLE} WHERE cow_count <> 0)
      SELECT (SELECT COUNT(*) FROM (SELECT * FROM raw EXCEPT SELECT * FROM sm) a)::int AS months_missing_or_different,
             (SELECT COUNT(*) FROM (SELECT * FROM sm EXCEPT SELECT * FROM raw) b)::int AS months_extra_or_different`)).rows[0];
  }
  return { schema, ok: x.missing_or_different === 0 && x.extra_or_different === 0
                     && months.months_missing_or_different === 0 && months.months_extra_or_different === 0,
           ...x, ...months, trigger: await triggersComplete(client, schema) };
}

module.exports = { enabled, ready, ensure, drop, verify, rebuildRange, buildInTx, hasSummary, triggerOn, triggersComplete, dropTriggers, TRIGGER, TABLE: S_TABLE, MONTH_TABLE: M_TABLE };
