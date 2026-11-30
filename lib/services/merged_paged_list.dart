// lib/services/merged_paged_list.dart
//
// Infinite scroll over SEVERAL paginated endpoints shown as one list sorted
// by date (newest first) — e.g. "All Activities" = treatments + vaccinations.
//
// Each source is a normal PaginatedListController (signed cursors, de-dup,
// stale-response guard, offline page cache). Every endpoint is already sorted
// newest-first by the server, so the merged list only needs a k-way merge:
// a record is shown once no unloaded record of any other source can be newer
// than it ("horizon"); loadMore() fetches the next page of the source that
// limits the horizon. Nothing is downloaded in full and nothing is sorted on
// the device beyond the loaded pages.
import 'package:flutter/widgets.dart';

import 'paginated_list_controller.dart';

class MergedSource {
  MergedSource({
    required this.key,
    required this.controller,
    required this.dateOf,
  });

  /// Tag added to each row as `_source` (e.g. 'treatment').
  final String key;
  final PaginatedListController controller;

  /// The date the server sorts this endpoint by (newest first).
  final DateTime? Function(Map<String, dynamic> row) dateOf;
}

class MergedPagedList extends ChangeNotifier {
  /// [newestFirst]: every source is sorted by date DESC (default); false =
  /// every source sorted ASC (e.g. upcoming tasks, soonest first).
  MergedPagedList(List<MergedSource> sources, {this.newestFirst = true}) : _all = sources {
    for (final s in _all) {
      s.controller.addListener(_changed);
    }
  }

  final List<MergedSource> _all;
  final bool newestFirst;
  Set<String>? _enabled; // null = all sources
  List<Map<String, dynamic>>? _cache;
  bool _disposed = false;

  Iterable<MergedSource> get _active =>
      _all.where((s) => _enabled == null || _enabled!.contains(s.key));

  /// Shows only these sources (e.g. a filter chip); null = all.
  Future<void> setEnabled(Set<String>? keys) async {
    _enabled = keys;
    _changed();
    await Future.wait(_active.where((s) => !s.controller.hasStarted).map((s) => s.controller.refresh()));
  }

  // Missing dates sort like the server: DESC NULLS FIRST / ASC NULLS LAST —
  // i.e. a missing date counts as the far future in both directions.
  static final _farFuture = DateTime(9999);
  DateTime _d(MergedSource s, Map<String, dynamic> r) => s.dateOf(r) ?? _farFuture;

  // a comes after b in display order
  bool _after(DateTime a, DateTime b) => newestFirst ? a.isBefore(b) : a.isAfter(b);

  /// Last date (in display order) that is safe to show: no unloaded record of
  /// any source can come before it.
  DateTime? get _horizon {
    DateTime? h;
    for (final s in _active) {
      final c = s.controller;
      if (!c.hasNext) continue;
      if (c.items.isEmpty) return newestFirst ? _farFuture : DateTime(0); // nothing safe yet
      final last = _d(s, c.items.last);
      if (h == null || _after(h, last)) h = last;
    }
    return h; // null = every source fully loaded
  }

  /// Merged rows, newest first, each tagged with `_source`.
  List<Map<String, dynamic>> get items => _cache ??= _build();

  List<Map<String, dynamic>> _build() {
    final h = _horizon;
    final out = <MapEntry<DateTime, Map<String, dynamic>>>[];
    for (final s in _active) {
      for (final r in s.controller.items) {
        final d = _d(s, r);
        if (h != null && _after(d, h)) break; // rows arrive in display order
        out.add(MapEntry(d, {...r, '_source': s.key}));
      }
    }
    out.sort((a, b) => newestFirst ? b.key.compareTo(a.key) : a.key.compareTo(b.key));
    return List.unmodifiable(out.map((e) => e.value));
  }

  bool get isLoading => _active.any((s) => !s.controller.hasStarted || s.controller.isLoading);
  bool get isLoadingMore => _active.any((s) => s.controller.isLoadingMore);
  bool get hasMore => _active.any((s) => s.controller.hasNext);
  bool get hasError => _active.any((s) => s.controller.hasError);
  Object? get error => _active.map((s) => s.controller.error).firstWhere((e) => e != null, orElse: () => null);

  /// First page of every enabled source.
  Future<void> refresh() => Future.wait(_active.map((s) => s.controller.refresh()));

  /// Next page of the source(s) that limit what can be shown.
  Future<void> loadMore() {
    final h = _horizon;
    if (h == null) return Future.value();
    final limiting = _active.where((s) =>
        s.controller.hasNext && (s.controller.items.isEmpty || !_after(_d(s, s.controller.items.last), h)));
    return Future.wait(limiting.map((s) => s.controller.loadMore()));
  }

  Future<void> retry() => Future.wait(_active.where((s) => s.controller.hasError).map((s) => s.controller.retry()));

  /// For NotificationListener<ScrollNotification>.
  bool onScroll(ScrollNotification n, {double threshold = 400}) {
    if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < threshold) loadMore();
    return false;
  }

  void _changed() {
    _cache = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _all) {
      s.controller.removeListener(_changed);
      s.controller.dispose();
    }
    super.dispose();
  }
}
