// Unit tests for utils/exports (no database).
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const ExcelJS = require('exceljs');
const { REPORTS } = require('../utils/exports/definitions');
const { CsvWriter, XlsxWriter, csvCell } = require('../utils/exports/writers');
const { buildBatchSql, buildCountSql, fileNameFor } = require('../utils/exports/runner');
const { dedupeKey } = require('../utils/exports/store');

const tmp = (ext) => path.join(os.tmpdir(), `calviq-export-test-${process.pid}-${Math.random().toString(36).slice(2)}.${ext}`);

test('every definition selects explicit columns from an alias-t table, with a date and unique keys', () => {
  assert.ok(Object.keys(REPORTS).length >= 20);
  for (const r of Object.values(REPORTS)) {
    assert.match(r.from, /^\s*\w+ t\b/, `${r.key}: main table alias must be t`);
    assert.ok(r.date && r.date.col && ['date', 'timestamptz'].includes(r.date.type), r.key);
    assert.equal(new Set(r.columns.map(c => c.key)).size, r.columns.length, `${r.key}: duplicate column keys`);
    for (const c of r.columns) assert.doesNotMatch(c.sql, /\*/, `${r.key}.${c.key}: no SELECT *`);
  }
});

test('CSV cells: quoting, Yes/No, numbers, formula-injection guard', () => {
  assert.equal(csvCell('plain', 'text'), 'plain');
  assert.equal(csvCell('a,b', 'text'), '"a,b"');
  assert.equal(csvCell('say "hi"', 'text'), '"say ""hi"""');
  assert.equal(csvCell('line1\nline2', 'text'), '"line1\nline2"');
  assert.equal(csvCell(null, 'text'), '');
  assert.equal(csvCell(true, 'bool'), 'Yes');
  assert.equal(csvCell(false, 'bool'), 'No');
  assert.equal(csvCell('-12.5', 'number'), '-12.5');          // negative numbers untouched
  assert.equal(csvCell('=HYPERLINK("x")', 'text'), `"'=HYPERLINK(""x"")"`);
  assert.equal(csvCell('+1', 'text'), "'+1");
  assert.equal(csvCell('@SUM', 'text'), "'@SUM");
});

test('CSV writer streams rows with a UTF-8 BOM and CRLF', async () => {
  const f = tmp('csv');
  const w = new CsvWriter(f, [{ key: 'a', header: 'Tag', type: 'text' }, { key: 'b', header: 'Litres', type: 'number' }]);
  await w.writeRows([{ a: 'GV001', b: 12.5 }, { a: 'काऊ, 2', b: null }]);
  await w.finish();
  const s = fs.readFileSync(f, 'utf8');
  fs.rmSync(f);
  assert.equal(s, '﻿Tag,Litres\r\nGV001,12.5\r\n"काऊ, 2",\r\n');
});

test('XLSX writer produces a valid workbook with typed cells', async () => {
  const f = tmp('xlsx');
  const cols = [
    { key: 'd', header: 'Date', type: 'date' }, { key: 'n', header: 'Litres', type: 'number' },
    { key: 'm', header: 'Cost', type: 'money' }, { key: 'b', header: 'Alive', type: 'bool' }, { key: 't', header: 'Note', type: 'text' },
  ];
  const w = new XlsxWriter(f, cols, 'Milk Production');
  await w.writeRows([{ d: '2026-11-26', n: '12.50', m: '1500', b: true, t: '=cmd' }, { d: null, n: null, m: null, b: false, t: 'ok' }]);
  await w.finish();
  const wb = new ExcelJS.Workbook();
  await wb.xlsx.readFile(f);
  fs.rmSync(f);
  const ws = wb.getWorksheet('Milk Production');
  assert.deepEqual(ws.getRow(1).values.slice(1), ['Date', 'Litres', 'Cost', 'Alive', 'Note']);
  const r2 = ws.getRow(2);
  assert.equal(r2.getCell(1).value.toISOString().slice(0, 10), '2026-11-26');
  assert.equal(r2.getCell(2).value, 12.5);
  assert.equal(r2.getCell(3).value, 1500);
  assert.equal(r2.getCell(4).value, 'Yes');
  assert.equal(r2.getCell(5).value, "'=cmd");
  assert.equal(ws.getRow(3).getCell(4).value, 'No');
});

test('batch SQL: tenant first, explicit columns, keyset on (date, id), no OFFSET', () => {
  const def = REPORTS.milk_entries;
  const first = buildBatchSql(def, { admin_id: 'A', start_date: '2026-11-01', end_date: '2026-11-30', filters: { cow_id: 'c1' } }, null, 'dated', 5000);
  assert.match(first.sql, /WHERE t\.admin_id = \$1/);
  assert.match(first.sql, /t\.entry_date >= \$2::date AND t\.entry_date <= \$3::date/);
  assert.match(first.sql, /t\.cow_id::text = \$4::text/);
  assert.match(first.sql, /ORDER BY t\.entry_date ASC, t\.id ASC LIMIT \$5/);
  assert.doesNotMatch(first.sql, /OFFSET|SELECT \*/);
  assert.deepEqual(first.params, ['A', '2026-11-01', '2026-11-30', 'c1', 5000]);
  const next = buildBatchSql(def, { admin_id: 'A' }, { d: '2026-11-02', id: 'u9' }, 'dated', 5000);
  assert.match(next.sql, /\(t\.entry_date, t\.id\) > \(\$2::date, \$3::uuid\)/);
  const nulls = buildBatchSql(def, { admin_id: 'A' }, { id: 'u9' }, 'nulls', 5000);
  assert.match(nulls.sql, /t\.entry_date IS NULL AND t\.id > \$2::uuid ORDER BY t\.id ASC/);
  // timestamp end date is inclusive of the whole day
  const ts = buildBatchSql(REPORTS.health_issues, { admin_id: 'A', end_date: '2026-11-30' }, null, 'dated', 10);
  assert.match(ts.sql, /t\.created_at < \(\$2::date \+ 1\)/);
});

test('count SQL keeps the same filters (works with a lateral join in FROM)', () => {
  const q = buildCountSql(REPORTS.feed_consumption, { admin_id: 'A', start_date: '2026-01-01', filters: { block_id: 'b1' } });
  assert.match(q.sql, /^SELECT COUNT\(\*\)::int AS n FROM feed_consumption_entries t/);
  assert.match(q.sql, /WHERE t\.admin_id = \$1 AND t\.entry_date >= \$2::date AND t\.block_id::text = \$3::text$/);
  assert.deepEqual(q.params, ['A', '2026-01-01', 'b1']);
});

test('file names: month, range, or date of export', () => {
  const def = REPORTS.milk_entries;
  assert.equal(fileNameFor(def, { format: 'xlsx', params: { start_date: '2026-11-01', end_date: '2026-11-30' } }), 'CalviQ_Milk_Production_Report_2026-11.xlsx');
  assert.equal(fileNameFor(def, { format: 'csv', params: { start_date: '2026-10-15', end_date: '2026-11-14' } }), 'CalviQ_Milk_Production_Report_2026-10-15_to_2026-11-14.csv');
  assert.match(fileNameFor(def, { format: 'csv', params: {} }), /^CalviQ_Milk_Production_Report_\d{4}-\d{2}-\d{2}\.csv$/);
});

test('dedupe key differs per farm, user, report, format and params', () => {
  const t = { admin_id: 'A', user_id: 'u1' };
  const k = dedupeKey(t, 'finance', 'xlsx', { start_date: '2026-11-01' });
  assert.equal(k, dedupeKey(t, 'finance', 'xlsx', { start_date: '2026-11-01' }));
  assert.notEqual(k, dedupeKey({ admin_id: 'B', user_id: 'u1' }, 'finance', 'xlsx', { start_date: '2026-11-01' }));
  assert.notEqual(k, dedupeKey({ admin_id: 'A', user_id: 'u2' }, 'finance', 'xlsx', { start_date: '2026-11-01' }));
  assert.notEqual(k, dedupeKey(t, 'finance', 'csv', { start_date: '2026-11-01' }));
  assert.notEqual(k, dedupeKey(t, 'finance', 'xlsx', { start_date: '2026-11-02' }));
});
