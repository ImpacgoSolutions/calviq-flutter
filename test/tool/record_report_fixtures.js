// Records REAL responses of the local test API for every endpoint the report
// screens call, into test/fixtures/report_screens_api.json (used by
// test/report_screens_test.dart).
//   node test/tool/record_report_fixtures.js   (backend running on :3000 with --env=test)
// Keys: path + '?' + sorted query, without startDate/endDate (custom ranges).
const path = require('path');
const fs = require('fs');
const SERVER = path.join(__dirname, '..', '..', 'calviq_server-production-main');
const req = m => require(path.join(SERVER, 'node_modules', m));
req('dotenv').config({ path: path.join(SERVER, '.env.test'), quiet: true });
const jwt = req('jsonwebtoken');
const { Pool } = req('pg');
const API = process.env.CALVIQ_API || 'http://127.0.0.1:3000/api';
const FARM = process.env.CALVIQ_FARM || 'farm_impacgo';

// The fixture is committed to git: no personal data. Emails → user<N>@example.com,
// phone numbers → +910000000000.
const seen = new Map();
const scrub = (s) => s
  .replace(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, (m) => {
    if (!seen.has(m)) seen.set(m, `user${seen.size + 1}@example.com`);
    return seen.get(m);
  })
  .replace(/\+?\b(?:91)?[6-9]\d{9}\b/g, '+910000000000');

const keyOf = (u) => {
  const [p, q = ''] = u.split('?');
  const qs = q.split('&').filter(x => x && !/^(startDate|endDate)=/.test(x)).sort().join('&');
  return qs ? `${p}?${qs}` : p;
};

(async () => {
  const pool = new Pool({ host: process.env.DB_HOST, port: +process.env.DB_PORT, database: process.env.DB_NAME, user: process.env.DB_USER, password: process.env.DB_PASSWORD, ssl: { rejectUnauthorized: false } });
  const admin = (await pool.query(`SELECT id FROM public.admins WHERE schema_name = $1`, [FARM])).rows[0];
  const block = (await pool.query(`SELECT id FROM "${FARM}".blocks WHERE is_active ORDER BY block_name LIMIT 1`)).rows[0];
  await pool.end();
  const token = jwt.sign({ userId: admin.id, role: 'admin', admin_id: admin.id, schema_name: FARM }, process.env.JWT_SECRET_KEY, { expiresIn: '10m' });

  const filters = ['day', 'week', 'month', 'year', 'custom&startDate=2026-01-01&endDate=2026-11-27'];
  const reports = ['animals', 'milk', 'feed', 'finance', 'health', 'inventory', 'reproduction', 'treatments', 'vaccinations'];
  const urls = [];
  for (const r of reports) for (const f of filters) urls.push(`/reports/${r}?filter=${f}`);
  urls.push('/reports/staff', '/reports/cows/block-summary', `/reports/cows/block/${block.id}`, '/reports/health/summary',
    '/milk/weekly-summary?weeks=8', '/finance/transactions?limit=120&sort_by=transaction_date&sort_order=desc',
    '/treatments?limit=50', '/vaccinations?limit=50', '/farm-settings', '/blocks');
  const out = { _meta: { farm: FARM, blockId: block.id, recordedAt: new Date().toISOString() } };
  for (const u of urls) {
    const r = await fetch(API + u, { headers: { Authorization: `Bearer ${token}` } });
    out[keyOf(u)] = { status: r.status, body: scrub(await r.text()) };
    if (r.status !== 200) console.log('non-200', r.status, u);
  }
  const file = path.join(__dirname, '..', 'fixtures', 'report_screens_api.json');
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, JSON.stringify(out));
  console.log(`recorded ${urls.length} responses → ${path.relative(process.cwd(), file)}`);
})().catch(e => { console.error(e.message); process.exit(1); });
