// lib/services/paginated_list_controller.dart
//
// Reusable infinite-scroll pagination for any CalviQ list endpoint that
// supports the server's standard pagination (see PAGINATION_AUDIT.md):
//
//   GET /api/<list>?limit=50[&cursor=…|&offset=…][&include_total=true][&search=…&filters…]
//   → { success, data: [...], pagination: { limit, has_more, next_cursor,
//       total_records (first page, only when include_total=true), … } }
//   — signed keyset cursors
//
// Behaviour:
//  • loads the first page on start / refresh / filter change
//  • loadMore() fetches the next page; guarded so only one request runs
//  • ignores responses that arrive after filters changed (no stale pages)
//  • de-duplicates records by `id`
//  • keeps already-loaded records when the next page fails
//  • stops when has_more is false; on CURSOR_INVALID restarts from page 1
// It is a ChangeNotifier so it works with the app's Provider architecture or
// directly with AnimatedBuilder / ListenableBuilder.
import 'package:flutter/widgets.dart';
import 'auth/api_client.dart';

class PaginatedListController extends ChangeNotifier {
  PaginatedListController({
    required this.endpoint,
    this.pageSize = 50,
    this.useCursor = true,
    this.includeTotal = false,
    Map<String, String> filters = const {},
    Future<dynamic> Function(String url)? fetch,
  })  : _filters = Map.of(filters),
        _fetchFn = fetch ?? ApiClient.getRaw;

  /// Performs the GET. Defaults to ApiClient.getRaw (auth + offline cache,
  /// and keeps the `pagination` block that ApiClient.get would strip);
  /// injectable for tests.
  final Future<dynamic> Function(String url) _fetchFn;

  /// Path without query string, e.g. '/treatments'.
  final String endpoint;
  final int pageSize;

  /// Keyset (cursor) paging — stable while new records are being added.
  /// Set false for endpoints where offset paging is preferred.
  final bool useCursor;

  /// Ask the server for the exact `total_records` on the first page
  /// (one extra COUNT query). Only for screens that display a total; without
  /// it [total] is the number of records loaded so far.
  final bool includeTotal;

  Map<String, String> _filters;
  final List<Map<String, dynamic>> _items = [];
  final Set<String> _ids = {};
  int _total = 0;
  bool _hasNext = true;
  String? _nextCursor;
  int _nextOffset = 0;
  bool _loading = false; // first page
  bool _loadingMore = false; // subsequent pages
  Object? _error; // error of the most recent request
  int _generation = 0; // bumps on reset → stale responses are dropped
  bool _cursorRestarting = false; // guards the one-time CURSOR_INVALID restart
  bool _started = false;
  bool _disposed = false;

  List<Map<String, dynamic>> get items => List.unmodifiable(_items);
  int get total => _total;

  /// Optional `summary` object some endpoints return with the first page
  /// (e.g. averages, counts per status) computed by the server over the
  /// same filters — use it for summary tiles instead of the loaded page.
  Map<String, dynamic>? get summary => _summary;
  Map<String, dynamic>? _summary;
  bool get hasNext => _hasNext;
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get hasError => _error != null;
  Object? get error => _error;
  bool get hasStarted => _started;
  Map<String, String> get filters => Map.unmodifiable(_filters);

  /// Replaces all filters (e.g. search text, tab) and reloads from page 1.
  Future<void> setFilters(Map<String, String?> filters) {
    final clean = <String, String>{};
    filters.forEach((k, v) {
      if (v != null && v.trim().isNotEmpty) clean[k] = v.trim();
    });
    if (_mapEquals(clean, _filters) && _started) return Future.value();
    _filters = clean;
    return refresh();
  }

  /// Clears loaded records and loads the first page again (pull-to-refresh).
  Future<void> refresh() async {
    _generation++;
    _items.clear();
    _ids.clear();
    _total = 0;
    _hasNext = true;
    _nextCursor = null;
    _nextOffset = 0;
    _summary = null;
    _error = null;
    _loadingMore = false;
    _loading = true;
    _started = true;
    _notify();
    await _fetch(_generation, first: true);
  }

  /// Loads the next page if there is one and nothing is in flight.
  Future<void> loadMore() async {
    if (!_started) return refresh();
    if (_loading || _loadingMore || !_hasNext || _error != null) return;
    _loadingMore = true;
    _notify();
    await _fetch(_generation, first: false);
  }

  /// Retries after an error (keeps already-loaded records).
  Future<void> retry() {
    _error = null;
    return _items.isEmpty ? refresh() : loadMore();
  }

  /// Hook for NotificationListener<ScrollNotification>: loads the next page
  /// when the user is within [threshold] pixels of the bottom.
  bool onScroll(ScrollNotification n, {double threshold = 400}) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < threshold) {
      loadMore();
    }
    return false;
  }

  Future<void> _fetch(int gen, {required bool first}) async {
    final params = <String, String>{..._filters, 'limit': '$pageSize'};
    if (first && includeTotal) params['include_total'] = 'true';
    if (!first) {
      if (useCursor && _nextCursor != null) {
        params['cursor'] = _nextCursor!;
      } else {
        params['offset'] = '$_nextOffset';
      }
    }
    final query = params.entries
        .map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    try {
      final res = await _fetchFn('$endpoint?$query');
      if (gen != _generation || _disposed) return; // filters changed meanwhile
      final data = res is Map ? res['data'] : res;
      final page = res is Map && res['pagination'] is Map ? res['pagination'] as Map : null;
      if (first) {
        _summary = res is Map && res['summary'] is Map
            ? Map<String, dynamic>.from(res['summary'] as Map)
            : null;
      }
      final rows = data is List ? data : const [];
      for (final r in rows) {
        if (r is! Map) continue;
        final m = Map<String, dynamic>.from(r);
        final id = m['id']?.toString();
        if (id != null && !_ids.add(id)) continue; // already shown
        _items.add(m);
      }
      if (page != null) {
        // The server counts only on the first page; cursor pages send no
        // total, so keep the page-1 value (never below what is loaded).
        final t = (page['total_records'] as num?)?.toInt();
        if (t != null) {
          _total = t;
        } else if (first || _total < _items.length) {
          _total = _items.length;
        }
        _hasNext = (page['has_more'] ?? page['has_next']) == true;
        _nextCursor = page['next_cursor']?.toString();
        _nextOffset = (page['next_offset'] as num?)?.toInt() ?? _items.length;
      } else {
        // Server without pagination support (or offline cache of a legacy
        // response): treat what we got as the complete list.
        _total = _items.length;
        _hasNext = false;
      }
      _error = null;
    } catch (e) {
      if (gen != _generation || _disposed) return;
      // The server rejected the cursor (tampered, expired after a server
      // change, or bound to other filters): restart cleanly from page 1 once.
      if (!first && e is ApiException && e.code == 'CURSOR_INVALID' && !_cursorRestarting) {
        _cursorRestarting = true;
        Future.microtask(() => refresh().whenComplete(() => _cursorRestarting = false));
        return;
      }
      _error = e;
    } finally {
      if (gen == _generation && !_disposed) {
        _loading = false;
        _loadingMore = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static bool _mapEquals(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
