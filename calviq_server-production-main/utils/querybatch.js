// Run several independent statements in ONE database round trip
// (PERFORMANCE_AUDIT.md P1-4 / plan B1).
//
// node-pg sends a parameterless query with the simple protocol, which accepts
// several statements and returns one result per statement. Values are parsed
// by the same per-type parsers as parameterized queries, so rows are identical.
//
// Parameters are inlined as literals, therefore ONLY server-trusted values are
// accepted: UUIDs, finite numbers, booleans, null, ISO dates (YYYY-MM-DD) and
// Date objects. Anything else throws — client-supplied text must keep using
// normal parameterized client.query().

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

function literal(v) {
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number') {
    if (!Number.isFinite(v)) throw new Error('queryBatch: non-finite number');
    return String(v);
  }
  if (typeof v === 'boolean') return v ? 'TRUE' : 'FALSE';
  if (v instanceof Date) {
    if (Number.isNaN(v.getTime())) throw new Error('queryBatch: invalid date');
    return `'${v.toISOString()}'`;
  }
  if (typeof v === 'string' && (UUID.test(v) || ISO_DATE.test(v))) return `'${v}'`;
  throw new Error('queryBatch: only uuid/number/boolean/date parameters may be inlined');
}

function inline(sql, params = []) {
  if (/\$\$/.test(sql)) throw new Error('queryBatch: dollar-quoted SQL is not supported');
  return sql.replace(/\$(\d+)\b/g, (_, n) => {
    const i = Number(n) - 1;
    if (i < 0 || i >= params.length) throw new Error(`queryBatch: missing parameter $${n}`);
    return literal(params[i]);
  });
}

// statements: [[sql, params], ...] → [result, ...] in the same order
async function queryBatch(client, statements) {
  if (!statements.length) return [];
  const text = statements.map(([sql, params]) => inline(String(sql).trim().replace(/;\s*$/, ''), params)).join(';\n');
  const r = await client.query(text);
  return Array.isArray(r) ? r : [r];
}

module.exports = { queryBatch, inline, literal };
