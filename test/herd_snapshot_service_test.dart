// Offline herd snapshot (A1) and offline pickers. Fake server and cache only.
import 'package:flutter_test/flutter_test.dart';
import 'package:calviq/services/animal_search_source.dart';
import 'package:calviq/services/herd_snapshot_service.dart';

/// Paged /cows and /calves like the server (cursor = offset here).
class FakeServer {
  FakeServer({this.cows = 450, this.calves = 120, this.failOnPage});
  final int cows, calves;
  final int? failOnPage;
  final List<String> urls = [];

  Future<dynamic> fetch(String url) async {
    urls.add(url);
    final u = Uri.parse('http://x$url');
    final isCalf = u.path == '/calves';
    final n = isCalf ? calves : cows;
    final start = int.tryParse(u.queryParameters['cursor'] ?? '') ?? 0;
    final limit = int.parse(u.queryParameters['limit']!);
    if (failOnPage != null && start ~/ limit == failOnPage) throw Exception('network');
    final page = [
      for (var i = start; i < start + limit && i < n; i++)
        {'id': '${isCalf ? 'k' : 'c'}$i', 'tag_number': '${isCalf ? 'C' : 'P'}${i.toString().padLeft(4, '0')}',
         'breed': i.isEven ? 'HF' : 'Jersey', 'status': isCalf ? null : (i % 5 == 0 ? 'Lactating' : (i % 7 == 0 ? 'Calf' : 'Dry'))}
    ];
    final next = start + page.length;
    return {'success': true, 'data': page, 'pagination': {'has_more': next < n, 'next_cursor': next < n ? '$next' : null}};
  }
}

void main() {
  test('downloads every page and stores the complete herd under the offline keys', () async {
    final srv = FakeServer();
    final store = <String, dynamic>{};
    final r = await HerdSnapshotService.refreshIfStale(
        force: true, fetch: srv.fetch, write: (k, v) async => store[k] = v, read: (k) async => store[k]);
    expect(r!.cows, 450);
    expect(r.calves, 120);
    expect((store['/cows'] as List).length, 450);
    expect((store['/calves'] as List).length, 120);
    expect((store['/cows/adults'] as List).every((c) => c['status'] != 'Calf'), isTrue);
    expect(srv.urls.where((u) => u.startsWith('/cows')).length, 3, reason: '200 per page: 3 pages for 450');
    expect(srv.urls.every((u) => u.contains('limit=200')), isTrue);
    expect(store[HerdSnapshotService.metaKey], isA<Map>());
  });

  test('a failed page never replaces a complete older snapshot', () async {
    final store = <String, dynamic>{'/cows': ['old'], '/calves': ['old']};
    final r = await HerdSnapshotService.refreshIfStale(
        force: true, fetch: FakeServer(failOnPage: 1).fetch, write: (k, v) async => store[k] = v, read: (k) async => store[k]);
    expect(r, isNull);
    expect(store['/cows'], ['old']);
    expect(store['/calves'], ['old']);
  });

  test('fresh snapshot is not downloaded again; stale one is; concurrent calls share one run', () async {
    final srv = FakeServer(cows: 10, calves: 5);
    final store = <String, dynamic>{};
    var now = DateTime(2026, 11, 27, 8);
    Future<HerdSnapshotResult?> run() => HerdSnapshotService.refreshIfStale(
        fetch: srv.fetch, write: (k, v) async => store[k] = v, read: (k) async => store[k], now: () => now);
    final both = await Future.wait([run(), run()]);
    expect(both[0], isNotNull);
    expect(srv.urls.length, 2, reason: 'one run for two concurrent callers');
    now = now.add(const Duration(hours: 2));
    expect(await run(), isNull, reason: 'younger than 6 h');
    expect(srv.urls.length, 2);
    now = now.add(const Duration(hours: 5));
    expect(await run(), isNotNull, reason: 'older than 6 h');
    expect(srv.urls.length, 4);
  });

  test('offline picker searches the whole snapshot — no network, no partial pages', () async {
    final srv = FakeServer();
    final store = <String, dynamic>{};
    await HerdSnapshotService.refreshIfStale(force: true, fetch: srv.fetch, write: (k, v) async => store[k] = v, read: (k) async => store[k]);
    var networkCalls = 0;
    final src = AnimalSearchSource<Map<String, dynamic>>(
      mapCow: (r) => r,
      mapCalf: (r) => r,
      fetch: (u) async { networkCalls++; throw Exception('offline'); },
      readCache: (k) async => store[k],
      isOnline: () => false,
    );
    await src.start();
    expect(src.isOffline, isTrue);
    expect(src.results.length, 570, reason: 'all 450 cows + 120 calves, not one cached page');
    expect(networkCalls, 0);
    src.search('P0449');
    expect(src.results.map((a) => a['tag_number']), ['P0449'], reason: 'the last cow is findable offline');
    src.dispose();
  });

  test('offline lactating and dam pickers apply their rules to the snapshot', () async {
    final store = <String, dynamic>{};
    await HerdSnapshotService.refreshIfStale(force: true, fetch: FakeServer().fetch, write: (k, v) async => store[k] = v, read: (k) async => store[k]);
    final lact = AnimalSearchSource<Map<String, dynamic>>(
        mapCow: (r) => r, cowFilters: const {'status': 'Lactating'}, readCache: (k) async => store[k], isOnline: () => false,
        fetch: (_) async => throw Exception('offline'));
    await lact.start();
    expect(lact.results.isNotEmpty && lact.results.every((c) => c['status'] == 'Lactating'), isTrue);
    final dam = AnimalSearchSource<Map<String, dynamic>>(
        mapCow: (r) => r, cowEndpoint: '/cows/adults', readCache: (k) async => store[k], isOnline: () => false,
        fetch: (_) async => throw Exception('offline'));
    await dam.start();
    expect(dam.results.every((c) => c['status'] != 'Calf'), isTrue);
    lact.dispose(); dam.dispose();
  });

  test('online: pickers still page from the server (unchanged)', () async {
    final srv = FakeServer();
    final src = AnimalSearchSource<Map<String, dynamic>>(
        mapCow: (r) => r, fetch: (u) async { final b = await srv.fetch(u) as Map; return {...b, 'pagination': {...(b['pagination'] as Map), 'total_records': 450}}; },
        readCache: (_) async => null, isOnline: () => true);
    await src.start();
    expect(src.isOffline, isFalse);
    expect(src.results.length, 30);
    src.dispose();
  });
}
