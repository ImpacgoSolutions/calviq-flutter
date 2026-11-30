// Retirement of the legacy unpaged list responses (ARCHITECTURE_REPORT.md §5).
//
// Before the paging work, these list endpoints returned the WHOLE table when called
// without paging parameters (e.g. /api/milk/all: 230 MB on a 1 M-row farm). The
// current app always pages them, but older app versions on users' phones may not.
//
// LEGACY_LISTS=paged  → a request to one of the endpoints below WITHOUT paging
//                       parameters is answered as page 1 (default 50 rows, standard
//                       { success, data, pagination } envelope) instead of the full
//                       table. Older apps unwrap `data` and show the first page
//                       instead of downloading everything.
// LEGACY_LISTS=full   → (default) unchanged behaviour. Deploying this code alone
//                       changes nothing.
//
// Only endpoints the current app never calls unpaged are listed (its own unpaged
// calls — small reference lists, reports, summaries — are untouched). Requests
// that already carry paging parameters, or filters that identify one record
// (?tag= on /cows and /calves), behave exactly as before.

const { wantsPagination, PAGINATION_DEFAULT_LIMIT } = require('./pagination');

const RETIRED = [
  '/api/milk/all', '/api/feed', '/api/blocks/:id/feed',
  '/api/treatments', '/api/vaccinations', '/api/issues', '/api/healthissue',
  '/api/calf-treatments', '/api/calf-vaccinations', '/api/calf-healthissues',
  '/api/insemination', '/api/heat-detection', '/api/pregnancy-scans', '/api/calving-records',
  '/api/cow-scc', '/api/mastitis', '/api/tasks',
  '/api/cows', '/api/calves', '/api/cows/adults', '/api/herd/tags',
  '/api/inventory/:id/transactions', '/api/compliance/movements', '/api/milk/quality-alerts',
].map(p => new RegExp('^' + p.replace(/:[a-z]+/g, '[^/]+') + '/?$'));

const mode = () => (String(process.env.LEGACY_LISTS || 'full').toLowerCase() === 'paged' ? 'paged' : 'full');

function isRetired(path) { return RETIRED.some(re => re.test(path)); }

// Express middleware — mount BEFORE the routes.
function legacyListsMiddleware(req, res, next) {
  if (mode() !== 'paged' || req.method !== 'GET' || !isRetired(req.path)) return next();
  const q = req.query || {};
  if (wantsPagination(q)) return next();
  if ((req.path === '/api/cows' || req.path === '/api/calves') && q.tag) return next(); // single-animal lookup: small, keep as is
  // Express 5: req.query is derived from req.url — add the page size to the URL itself.
  req.url += (req.url.includes('?') ? '&' : '?') + `limit=${PAGINATION_DEFAULT_LIMIT}`;
  res.set('X-Legacy-List', 'paged');
  next();
}

module.exports = { legacyListsMiddleware, isRetired, mode, RETIRED };
