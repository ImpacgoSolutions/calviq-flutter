// MergedPagedList: k-way merge of paginated endpoints (fake servers, no network).
import 'package:flutter_test/flutter_test.dart';
import 'package:calviq/services/merged_paged_list.dart';
import 'package:calviq/services/paginated_list_controller.dart';

/// Endpoint with [n] rows dated one per [stepH] hours back from [start], newest first.
class DatedServer {
  DatedServer(this.prefix, this.n, {this.stepH = 1, this.offsetH = 0, this.failOnCall});
  final String prefix;
  final int n, stepH, offsetH;
  final int? failOnCall;
  int calls = 0;
  final start = DateTime.utc(2026, 11, 26, 12);

  Future<dynamic> fetch(String url) async {
    calls++;
    if (calls == failOnCall) throw Exception('network down');
    final q = Uri.parse('http://x$url').queryParameters;
    final limit = int.parse(q['limit']!);
    final from = q['cursor'] != null ? int.parse(q['cursor']!) : 0;
    final rows = List.generate(n, (i) => {
          'id': '$prefix$i',
          'date': start.subtract(Duration(hours: offsetH + i * stepH)).toIso8601String(),
        }).skip(from).take(limit).toList();
    final next = from + rows.length;
    return {'success': true, 'data': rows, 'pagination': {'has_more': next < n, 'next_cursor': next < n ? '$next' : null}};
  }
}

DateTime? dateOf(Map<String, dynamic> r) => DateTime.tryParse(r['date']?.toString() ?? '');

MergedPagedList merged(DatedServer a, DatedServer b, {int pageSize = 50}) => MergedPagedList([
      MergedSource(key: 'a', controller: PaginatedListController(endpoint: '/a', pageSize: pageSize, fetch: a.fetch), dateOf: dateOf),
      MergedSource(key: 'b', controller: PaginatedListController(endpoint: '/b', pageSize: pageSize, fetch: b.fetch), dateOf: dateOf),
    ]);

void main() {
  test('first page: shows only rows that are already in final order', () async {
    // a: hourly; b: every 10 hours — after one page of each, b reaches far older dates
    final a = DatedServer('a', 500), b = DatedServer('b', 500, stepH: 10);
    final m = merged(a, b);
    await m.refresh();
    final items = m.items;
    expect(items, isNotEmpty);
    // nothing older than a's last loaded row (49 h back) may be shown yet
    expect(items.every((r) => !dateOf(r)!.isBefore(DateTime.utc(2026, 11, 26, 12).subtract(const Duration(hours: 49)))), isTrue);
    expect(m.hasMore, isTrue);
    m.dispose();
  });

  test('walking to the end returns every row of both sources exactly once, newest first', () async {
    final a = DatedServer('a', 230), b = DatedServer('b', 120, stepH: 3, offsetH: 1);
    final m = merged(a, b);
    await m.refresh();
    var guard = 0;
    while (m.hasMore && guard++ < 100) {
      await m.loadMore();
    }
    final items = m.items;
    expect(items.length, 350);
    expect(items.map((r) => r['id']).toSet().length, 350);
    for (var i = 1; i < items.length; i++) {
      expect(dateOf(items[i])!.isAfter(dateOf(items[i - 1])!), isFalse, reason: 'order broken at $i');
    }
    expect(items.where((r) => r['_source'] == 'b').length, 120);
    // requests: pages only (no full downloads): 230/50 → 5 pages, 120/50 → 3 pages
    expect(a.calls, 5);
    expect(b.calls, 3);
    m.dispose();
  });

  test('loadMore fetches only the source that limits the horizon', () async {
    final a = DatedServer('a', 500), b = DatedServer('b', 500, stepH: 10);
    final m = merged(a, b);
    await m.refresh();
    await m.loadMore();
    expect(a.calls, 2, reason: 'a limits the horizon');
    expect(b.calls, 1, reason: 'b already covers older dates');
    m.dispose();
  });

  test('filter: enabling one source shows only it', () async {
    final a = DatedServer('a', 60), b = DatedServer('b', 60);
    final m = merged(a, b);
    await m.refresh();
    await m.setEnabled({'b'});
    while (m.hasMore) {
      await m.loadMore();
    }
    expect(m.items.length, 60);
    expect(m.items.every((r) => r['_source'] == 'b'), isTrue);
    await m.setEnabled(null);
    expect(m.items.any((r) => r['_source'] == 'a'), isTrue);
    m.dispose();
  });

  test('a failed next page keeps loaded rows; retry continues', () async {
    final a = DatedServer('a', 120, failOnCall: 2), b = DatedServer('b', 10, stepH: 100);
    final m = merged(a, b);
    await m.refresh();
    final before = m.items.length;
    await m.loadMore(); // a page 2 fails
    expect(m.hasError, isTrue);
    expect(m.items.length, before, reason: 'loaded rows kept');
    await m.retry();
    expect(m.hasError, isFalse);
    while (m.hasMore) {
      await m.loadMore();
    }
    expect(m.items.length, 130);
    m.dispose();
  });

  test('ascending merge (soonest first): complete and ordered', () async {
    final a = AscServer('a', 140), b = AscServer('b', 75, stepH: 2);
    final m = MergedPagedList([
      MergedSource(key: 'a', controller: PaginatedListController(endpoint: '/a', fetch: a.fetch), dateOf: dateOf),
      MergedSource(key: 'b', controller: PaginatedListController(endpoint: '/b', fetch: b.fetch), dateOf: dateOf),
    ], newestFirst: false);
    await m.refresh();
    expect(m.items.every((r) => !dateOf(r)!.isAfter(DateTime.utc(2026, 11, 26, 12).add(const Duration(hours: 49)))), isTrue);
    while (m.hasMore) {
      await m.loadMore();
    }
    final items = m.items;
    expect(items.length, 215);
    expect(items.map((r) => r['id']).toSet().length, 215);
    for (var i = 1; i < items.length; i++) {
      expect(dateOf(items[i])!.isBefore(dateOf(items[i - 1])!), isFalse, reason: 'order broken at ');
    }
    m.dispose();
  });

  test('empty sources', () async {
    final m = merged(DatedServer('a', 0), DatedServer('b', 0));
    await m.refresh();
    expect(m.items, isEmpty);
    expect(m.hasMore, isFalse);
    expect(m.isLoading, isFalse);
    m.dispose();
  });
}

/// Ascending endpoint (soonest first): rows dated forward from start.
class AscServer extends DatedServer {
  AscServer(super.prefix, super.n, {super.stepH});
  @override
  Future<dynamic> fetch(String url) async {
    calls++;
    final q = Uri.parse('http://x$url').queryParameters;
    final limit = int.parse(q['limit']!);
    final from = q['cursor'] != null ? int.parse(q['cursor']!) : 0;
    final rows = List.generate(n, (i) => {'id': '$prefix$i', 'date': start.add(Duration(hours: i * stepH)).toIso8601String()})
        .skip(from).take(limit).toList();
    final next = from + rows.length;
    return {'success': true, 'data': rows, 'pagination': {'has_more': next < n, 'next_cursor': next < n ? '$next' : null}};
  }
}

