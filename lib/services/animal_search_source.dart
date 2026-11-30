// lib/services/animal_search_source.dart
//
// Search-as-you-type data source for animal pickers (cows, optionally
// followed by calves). Replaces "download the whole herd, filter on the
// device": records are loaded 30 at a time from the server's standard
// paginated endpoints and searched server-side
//
//   GET /api/cows?limit=30&sort_by=tag_number&sort_order=asc[&search=…]
//   GET /api/calves?limit=30&sort_by=tag_number&sort_order=asc[&search=…]
//
// (tag number, serial number or breed). Same animals as before: active cows,
// then active calves, in tag order.
//
// Offline: pages and searches already fetched come from ApiClient's cache.
// If the server cannot be reached and nothing is loaded, the herd lists
// cached by the app's full-list calls (/cows, /calves — the same cache the
// pickers used before) are filtered on the device, so a picker still works
// offline as it did before.
//
// UI-agnostic: each picker keeps its own layout and maps rows into whatever
// shape it already uses via [mapCow] / [mapCalf].
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'auth/api_client.dart';
import 'connectivity_service.dart';
import 'local_db_service.dart';
import 'paginated_list_controller.dart';

class AnimalSearchSource<T> extends ChangeNotifier {
  AnimalSearchSource({
    required this.mapCow,
    this.mapCalf,
    this.cowEndpoint = '/cows',
    this.cowFilters = const {},
    int pageSize = 30,
    this.debounce = const Duration(milliseconds: 300),
    Future<dynamic> Function(String url)? fetch,
    Future<dynamic> Function(String key)? readCache,
    bool Function()? isOnline,
  })  : _readCache = readCache ?? LocalDbService.getCachedResponse,
        _isOnline = isOnline ?? (() => ConnectivityService.isOnline) {
    _cows = PaginatedListController(
        endpoint: cowEndpoint, pageSize: pageSize, includeTotal: true, filters: {..._base, ...cowFilters}, fetch: fetch);
    _cows.addListener(_changed);
    if (mapCalf != null) {
      _calves = PaginatedListController(
          endpoint: '/calves', pageSize: pageSize, includeTotal: true, filters: _base, fetch: fetch);
      _calves!.addListener(_changed);
    }
  }

  static const Map<String, String> _base = {'sort_by': 'tag_number', 'sort_order': 'asc'};

  /// Cow list endpoint: `/cows` (all active cows) or e.g. `/cows/adults`
  /// (parent pickers). Both page and search the same way.
  final String cowEndpoint;

  /// Extra server filters for the cow list only (e.g. {'status': 'Lactating'}).
  final Map<String, String> cowFilters;

  /// Maps a server row (`/cows` or `/calves`) to the picker's own type.
  final T Function(Map<String, dynamic> row) mapCow;
  final T Function(Map<String, dynamic> row)? mapCalf;
  final Duration debounce;
  final Future<dynamic> Function(String key) _readCache;
  final bool Function() _isOnline;

  /// Device is offline: search the complete offline herd snapshot instead of
  /// whichever pages happen to be cached (HerdSnapshotService).
  bool _forcedOffline = false;

  late final PaginatedListController _cows;
  PaginatedListController? _calves;
  Timer? _timer;
  String _query = '';
  bool _disposed = false;

  // Offline fallback: full herd lists from the app cache (null = not loaded)
  List<Map<String, dynamic>>? _offlineCows;
  List<Map<String, dynamic>> _offlineCalves = const [];
  bool _offlineTried = false;

  String get query => _query;

  /// True while showing the cached herd because the server is unreachable.
  bool get isOffline =>
      _offlineCows != null &&
      (_forcedOffline || (_cows.hasError && _cows.items.isEmpty && _cows.error is! ApiException));

  /// Loaded matches: cows first; calves are shown once all matching cows are
  /// loaded (so the list never reshuffles while scrolling). Mapped once per
  /// change, so the same objects are returned until new data arrives.
  List<T> get results => _cache ??= _build();
  List<T>? _cache;

  List<T> _build() {
    if (isOffline) {
      final calves = mapCalf != null ? _offlineCalves.where(_matches).map(mapCalf!) : const <Never>[];
      return List.unmodifiable([..._offlineCows!.where(_matches).map(mapCow), ...calves]);
    }
    final out = _cows.items.map(mapCow).toList();
    final c = _calves;
    if (c != null && !_cows.hasNext) out.addAll(c.items.map(mapCalf!));
    return List.unmodifiable(out);
  }

  // Same fields the server searches: tag number, serial number, breed.
  bool _matches(Map<String, dynamic> r) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return ['tag_number', 'serial_number', 'breed']
        .any((k) => (r[k]?.toString().toLowerCase() ?? '').contains(q));
  }

  /// Exact number of matching animals (server count, first page).
  int get total => isOffline ? results.length : _cows.total + (_calves?.total ?? 0);

  bool get hasStarted => _cows.hasStarted;

  /// First page of a new search still loading.
  bool get isLoading => !_cows.hasStarted || _cows.isLoading || (_calves?.isLoading ?? false);
  bool get isLoadingMore => _cows.isLoadingMore || (_calves?.isLoadingMore ?? false);
  bool get hasMore => !isOffline && (_cows.hasNext || (_calves?.hasNext ?? false));
  bool get hasError => !isOffline && (_cows.hasError || (_calves?.hasError ?? false));

  /// Loads the first page (call once when the picker opens).
  Future<void> start() async {
    if (_cows.hasStarted) return;
    if (!_isOnline()) {
      // Offline: cached pages only cover what was viewed online — use the full snapshot.
      _forcedOffline = true;
      await _maybeOffline(force: true);
      if (_offlineCows != null) return;
      _forcedOffline = false; // no snapshot yet: fall back to the cached pages as before
    }
    await Future.wait([_cows.refresh(), if (_calves != null) _calves!.refresh()]);
    await _maybeOffline();
  }

  /// Debounced server-side search; an empty query lists everything again.
  void search(String text, {bool immediate = false}) {
    _query = text.trim();
    _timer?.cancel();
    if (isOffline) {
      _changed(); // filter the cached herd right away
      return;
    }
    if (immediate) {
      _apply();
    } else {
      _timer = Timer(debounce, _apply);
    }
  }

  void _apply() {
    if (_disposed) return;
    final f = {..._base, if (_query.isNotEmpty) 'search': _query};
    _cows.setFilters({...f, ...cowFilters});
    _calves?.setFilters(f);
  }

  /// Next page: cows until exhausted, then calves.
  Future<void> loadMore() {
    if (isOffline) return Future.value();
    if (_cows.hasNext) return _cows.loadMore();
    return _calves?.loadMore() ?? Future.value();
  }

  Future<void> retry() =>
      Future.wait([if (_cows.hasError) _cows.retry(), if (_calves?.hasError ?? false) _calves!.retry()]);

  /// For NotificationListener<ScrollNotification>: loads more near the bottom.
  bool onScroll(ScrollNotification n, {double threshold = 400}) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < threshold) loadMore();
    return false;
  }

  // Server unreachable and nothing loaded → use the cached full herd lists.
  Future<void> _maybeOffline({bool force = false}) async {
    if (!force && (_offlineTried || !_cows.hasError || _cows.items.isNotEmpty || _cows.error is ApiException)) return;
    _offlineTried = true;
    Future<List<Map<String, dynamic>>> read(String key) async {
      try {
        final raw = await _readCache(key);
        final list = raw is List ? raw : (raw is Map && raw['data'] is List ? raw['data'] as List : const []);
        return list.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      } catch (_) {
        return const [];
      }
    }

    var cows = await read(cowEndpoint);
    if (cows.isEmpty && cowEndpoint == '/cows/adults') {
      // older cache: the full herd list, minus calves (same rule as /cows/adults)
      cows = (await read('/cows')).where((c) => c['status']?.toString() != 'Calf').toList();
    }
    final calves = mapCalf != null ? await read('/calves') : const <Map<String, dynamic>>[];
    if (cowFilters.isNotEmpty) {
      cows = cows.where((c) => cowFilters.entries.every((e) => c[e.key]?.toString() == e.value)).toList();
    }
    if (_disposed || (cows.isEmpty && calves.isEmpty)) return;
    _offlineCows = cows;
    _offlineCalves = calves;
    _changed();
  }

  void _changed() {
    _cache = null;
    if (!_disposed) notifyListeners();
    if (!_offlineTried && _cows.hasError && _cows.items.isEmpty) _maybeOffline();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _cows.removeListener(_changed);
    _cows.dispose();
    _calves?.removeListener(_changed);
    _calves?.dispose();
    super.dispose();
  }
}
