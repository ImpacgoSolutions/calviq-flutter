// Unit tests for the growth-monitor threshold logic (no database).
const test = require('node:test');
const assert = require('node:assert');
const { assess, ROW_LIMIT, BYTE_LIMIT } = require('../utils/partitioning/growth');

test('small, slow-growing table is ok', () => {
  const r = assess(432, 300_000, 72);
  assert.equal(r.level, 'ok');
  assert.ok(r.months_to_threshold > 1000);
});

test('no growth → no projection', () => {
  assert.deepEqual(assess(10, 1000, 0), { level: 'ok', months_to_threshold: null });
});

test('half of the row or size threshold → watch', () => {
  assert.equal(assess(ROW_LIMIT / 2, 1, 0).level, 'watch');
  assert.equal(assess(1000, BYTE_LIMIT / 2, 0).level, 'watch');
});

test('projected to reach the threshold within 12 months → watch', () => {
  const r = assess(1_000_000, 100 * 1024 ** 2, 2_000_000); // 19 M rows left at 2 M/month
  assert.equal(r.level, 'watch');
  assert.equal(r.months_to_threshold, 10);
});

test('size projection is used when it is reached before the row limit', () => {
  // 1 kB per row: 5 GB is ~5.2 M rows, far below 20 M rows
  const r = assess(1_000_000, 1_000_000 * 1024, 1_000_000);
  assert.equal(r.months_to_threshold, 4);
});

test('at or above either threshold → partition', () => {
  assert.equal(assess(ROW_LIMIT, 1, 0).level, 'partition');
  assert.equal(assess(1, BYTE_LIMIT, 0).level, 'partition');
});
