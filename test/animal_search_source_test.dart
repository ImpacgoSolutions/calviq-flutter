// Tests for AnimalSearchSource (search-as-you-type animal pickers) and the
// controller's include_total option. Fake server only — no network.
import 'package:flutter_test/flutter_test.dart';
import 'package:calviq/services/animal_search_source.dart';
import 'package:calviq/services/paginated_list_controller.dart';

/// Mimics /cows and /calves: tag-ordered, server-side search, signed-cursor
/// style paging, total_records only when include_total=true.
class FakeHerd {
  FakeHerd({this.cows = 70, this.calves = 40});
  final int cows, calves;
  final List<String> urls = [];

  Future<dynamic> fetch(String url) async {
    urls.add(url);
    final u = Uri.parse('http://x$url');
    final q = u.queryParameters;
    final isCalf = u.path == '/calves';
    final n = isCalf ? calves : cows;
    var all = List.generate(n, (i) => {
          'id': '${isCalf ? 'k' : 'c'}$i',
          'tag_number': '${isCalf ? 'C' : 'P'}${i.toString().padLeft(4, '0')}',
          'breed': i.isEven ? 'HF' : 'Jersey',
          'block_id': 'b1',
        });
    final search = q['search'];
    if (search != null) {
      all = all
          .where((r) => r['tag_number']!.toLowerCase().contains(search.toLowerCase()) ||
              r['breed']!.toLowerCase().contains(search.toLowerCase()))
          .toList();
    }
    final limit = int.parse(q['limit']!);
    final start = q['cursor'] != null ? int.parse(q['cursor']!) : 0;
    final page = all.skip(start).take(limit).toList();
    final next = start + page.length;
    return {
      'success': true,
      'data': page,
      'pagination': {
        'limit': limit,
        'has_more': next < all.length,
        'next_cursor': next < all.length ? '$next' : null,
        'total_records': q['include_total'] == 'true' && q['cursor'] == null ? all.length : null,
      },
    };
  }
}

Map<String, dynamic> cowMap(Map<String, dynamic> r) => {...r, 'is_calf': false};
Map<String, dynamic> calfMap(Map<String, dynamic> r) => {...r, 'is_calf': true};

void main() {
  test('first page only: 30 cows, not the whole herd; exact total', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, mapCalf: calfMap, fetch: s.fetch);
    await src.start();
    expect(src.results.length, 30);
    expect(src.results.every((a) => a['is_calf'] == false), isTrue, reason: 'calves wait until cows are exhausted');
    expect(src.total, 110);
    expect(src.hasMore, isTrue);
    expect(s.urls.every((u) => u.contains('limit=30') && u.contains('sort_by=tag_number')), isTrue);
    expect(s.urls.where((u) => u.contains('include_total=true')).length, 2);
    src.dispose();
  });

  test('scrolling loads cows, then calves; every animal exactly once, in order', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, mapCalf: calfMap, fetch: s.fetch);
    await src.start();
    while (src.hasMore) {
      await src.loadMore();
    }
    final ids = src.results.map((a) => a['id']).toList();
    expect(ids.length, 110);
    expect(ids.toSet().length, 110);
    expect(ids.take(70).every((id) => id.toString().startsWith('c')), isTrue);
    expect(ids.skip(70).every((id) => id.toString().startsWith('k')), isTrue);
    expect(s.urls.where((u) => u.contains('cursor=')).every((u) => !u.contains('include_total')), isTrue,
        reason: 'only the first page asks for the total');
    src.dispose();
  });

  test('search runs on the server and resets paging', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, mapCalf: calfMap, fetch: s.fetch, debounce: Duration.zero);
    await src.start();
    src.search('P001', immediate: true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(src.query, 'P001');
    expect(src.results.map((a) => a['tag_number']), everyElement(contains('P001')));
    expect(src.results.length, 10); // P0010..P0019
    expect(src.total, 10);
    expect(s.urls.last, contains('search=P001'));
    src.search('', immediate: true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(src.results.length, 30);
    src.dispose();
  });

  test('cows-only picker never calls /calves', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, fetch: s.fetch);
    await src.start();
    while (src.hasMore) {
      await src.loadMore();
    }
    expect(src.results.length, 70);
    expect(s.urls.any((u) => u.startsWith('/calves')), isFalse);
    src.dispose();
  });

  test('results are stable objects between changes (selection by identity or id works)', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, fetch: s.fetch);
    await src.start();
    expect(identical(src.results, src.results), isTrue);
    expect(identical(src.results.first, src.results.first), isTrue);
    src.dispose();
  });

  test('offline: falls back to the cached full herd and filters on the device', () async {
    Future<dynamic> offline(String url) async => throw Exception('SocketException: Network is unreachable');
    final cache = {
      '/cows': [
        {'id': 'c1', 'tag_number': 'P0001', 'breed': 'HF'},
        {'id': 'c2', 'tag_number': 'P0002', 'breed': 'Jersey'},
      ],
      '/calves': [
        {'id': 'k1', 'tag_number': 'C0001', 'breed': 'HF'},
      ],
    };
    final src = AnimalSearchSource(
        mapCow: cowMap, mapCalf: calfMap, fetch: offline, readCache: (k) async => cache[k], debounce: Duration.zero);
    await src.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(src.isOffline, isTrue);
    expect(src.hasError, isFalse);
    expect(src.results.map((a) => a['id']), ['c1', 'c2', 'k1']);
    expect(src.hasMore, isFalse);
    src.search('jersey');
    expect(src.results.map((a) => a['id']), ['c2']);
    expect(src.total, 1);
    src.search('');
    expect(src.results.length, 3);
    src.dispose();
  });

  test('offline with nothing cached: shows the error state', () async {
    Future<dynamic> offline(String url) async => throw Exception('SocketException: Network is unreachable');
    final src = AnimalSearchSource(mapCow: cowMap, fetch: offline, readCache: (k) async => null);
    await src.start();
    expect(src.isOffline, isFalse);
    expect(src.hasError, isTrue);
    expect(src.results, isEmpty);
    src.dispose();
  });

  test('PaginatedListController sends include_total only when asked, first page only', () async {
    final urls = <String>[];
    Future<dynamic> fetch(String url) async {
      urls.add(url);
      return {'success': true, 'data': [{'id': '${urls.length}'}], 'pagination': {'has_more': urls.length < 2, 'next_cursor': urls.length < 2 ? 'x' : null}};
    }
    final plain = PaginatedListController(endpoint: '/a', fetch: fetch);
    await plain.refresh();
    expect(urls.single.contains('include_total'), isFalse);
    urls.clear();
    final counted = PaginatedListController(endpoint: '/b', includeTotal: true, fetch: fetch);
    await counted.refresh();
    await counted.loadMore();
    expect(urls.first, contains('include_total=true'));
    expect(urls.last.contains('include_total'), isFalse);
    // without a server total, total = records loaded so far
    expect(counted.total, 2);
  });

  test('cowEndpoint + cowFilters: parent / lactating pickers query their own endpoint and filter', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(
        mapCow: cowMap, fetch: s.fetch, cowEndpoint: '/cows/adults', cowFilters: const {'status': 'Lactating'});
    await src.start();
    expect(s.urls.first, startsWith('/cows/adults?'));
    expect(Uri.parse('http://x${s.urls.first}').queryParameters['status'], 'Lactating');
    src.search('HF', immediate: true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    final last = Uri.parse('http://x${s.urls.last}');
    expect(last.path, '/cows/adults');
    expect(last.queryParameters['status'], 'Lactating', reason: 'filter kept while searching');
    expect(last.queryParameters['search'], 'HF');
    src.dispose();
  });

  test('defaults unchanged: /cows without extra filters', () async {
    final s = FakeHerd();
    final src = AnimalSearchSource(mapCow: cowMap, fetch: s.fetch);
    await src.start();
    final u = Uri.parse('http://x${s.urls.first}');
    expect(u.path, '/cows');
    expect(u.queryParameters.containsKey('status'), isFalse);
    src.dispose();
  });
}
