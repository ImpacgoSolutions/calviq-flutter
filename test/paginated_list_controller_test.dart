// Tests for PaginatedListController.
//  • "fake server" group: deterministic edge cases (no network).
//  • "live server" group: runs only when CALVIQ_LIVE_API is set, e.g.
//      flutter test test/paginated_list_controller_test.dart \
//        --dart-define=CALVIQ_LIVE_API=http://localhost:3000/api
//    and walks a real paginated endpoint on the local TEST server.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:calviq/services/auth/api_client.dart';
import 'package:calviq/services/paginated_list_controller.dart';
import 'package:calviq/services/treatment_api_service.dart';
import 'package:calviq/utils/constants.dart';

/// In-memory paginated endpoint that mimics the server contract.
class FakeServer {
  FakeServer(this.total, {this.failOnCall});
  final int total;
  final int? failOnCall;
  final List<String> urls = [];
  int calls = 0;
  Completer<void>? gate; // when set, responses wait until completed

  Future<dynamic> fetch(String url) async {
    calls++;
    urls.add(url);
    if (gate != null) await gate!.future;
    if (failOnCall == calls) throw Exception('network down');
    final q = Uri.parse('http://x$url').queryParameters;
    final limit = int.parse(q['limit']!);
    final search = q['search'];
    var all = List.generate(total, (i) => {'id': 'r$i', 'name': 'item $i'});
    if (search != null) all = all.where((r) => r['name']!.contains(search)).toList();
    final start = q['cursor'] != null ? int.parse(q['cursor']!) : int.parse(q['offset'] ?? '0');
    final page = all.skip(start).take(limit).toList();
    final next = start + page.length;
    return {
      'success': true,
      'data': page,
      'pagination': {
        'total_records': all.length,
        'has_next': next < all.length,
        'next_cursor': next < all.length ? '$next' : null,
        'next_offset': next < all.length ? next : null,
      },
    };
  }
}

void main() {
  group('PaginatedListController — fake server', () {
    test('loads first page, then more, then stops at has_next=false', () async {
      final s = FakeServer(120);
      final c = PaginatedListController(endpoint: '/x', pageSize: 50, fetch: s.fetch);
      await c.refresh();
      expect(c.items.length, 50);
      expect(c.total, 120);
      expect(c.hasNext, isTrue);
      await c.loadMore();
      await c.loadMore();
      expect(c.items.length, 120);
      expect(c.hasNext, isFalse);
      final callsBefore = s.calls;
      await c.loadMore(); // nothing left → no request
      expect(s.calls, callsBefore);
      expect(c.items.map((e) => e['id']).toSet().length, 120, reason: 'no duplicates');
    });

    test('concurrent loadMore calls send only one request', () async {
      final s = FakeServer(500);
      final c = PaginatedListController(endpoint: '/x', pageSize: 50, fetch: s.fetch);
      await c.refresh();
      s.gate = Completer();
      final a = c.loadMore(), b = c.loadMore(), d = c.loadMore();
      s.gate!.complete();
      await Future.wait([a, b, d]);
      expect(s.calls, 2, reason: 'first page + exactly one next page');
      expect(c.items.length, 100);
    });

    test('filter change resets to page 1 and drops stale responses', () async {
      final s = FakeServer(300);
      final c = PaginatedListController(endpoint: '/x', pageSize: 50, fetch: s.fetch);
      await c.refresh();
      s.gate = Completer();
      final stale = c.loadMore(); // in flight with old filters
      final fresh = c.setFilters({'search': 'item 1'});
      s.gate!.complete();
      await Future.wait([stale, fresh]);
      expect(c.items.every((e) => (e['name'] as String).contains('item 1')), isTrue);
      expect(s.urls.last, contains('search=item+1'));
      expect(s.urls.last, isNot(contains('cursor=')));
    });

    test('error keeps loaded records and retry continues', () async {
      final s = FakeServer(200, failOnCall: 2);
      final c = PaginatedListController(endpoint: '/x', pageSize: 50, fetch: s.fetch);
      await c.refresh();
      await c.loadMore(); // fails
      expect(c.hasError, isTrue);
      expect(c.items.length, 50, reason: 'previous records preserved');
      await c.retry();
      expect(c.hasError, isFalse);
      expect(c.items.length, 100);
    });

    test('legacy (non-paginated) response is treated as complete list', () async {
      final c = PaginatedListController(endpoint: '/x', fetch: (_) async => [
            {'id': 1},
            {'id': 2}
          ]);
      await c.refresh();
      expect(c.items.length, 2);
      expect(c.hasNext, isFalse);
    });

    test('spec format: has_more drives paging, total kept when cursor pages omit it', () async {
      var n = 0;
      final c = PaginatedListController(endpoint: '/x', pageSize: 2, fetch: (url) async {
        n++;
        final cursor = Uri.parse('http://x$url').queryParameters['cursor'];
        return {
          'success': true,
          'data': [{'id': 'a$n'}, {'id': 'b$n'}],
          'pagination': {
            'limit': 2,
            'has_more': n < 3,
            'next_cursor': n < 3 ? 'c$n' : null,
            'total_records': cursor == null ? 6 : null, // count on page 1 only
          },
        };
      });
      await c.refresh();
      expect(c.total, 6);
      await c.loadMore();
      expect(c.total, 6, reason: 'kept from page 1');
      await c.loadMore();
      expect(c.hasNext, isFalse);
      expect(c.items.length, 6);
      await c.loadMore();
      expect(n, 3, reason: 'stops when has_more is false');
    });

    test('CURSOR_INVALID restarts from page 1 once (no loop)', () async {
      var n = 0;
      final c = PaginatedListController(endpoint: '/x', pageSize: 1, fetch: (url) async {
        n++;
        if (Uri.parse('http://x$url').queryParameters['cursor'] != null) {
          throw ApiException('CURSOR_INVALID', 'cursor is invalid', 400); // every cursor rejected
        }
        return {
          'success': true,
          'data': [{'id': 'p1'}],
          'pagination': {'limit': 1, 'has_more': true, 'next_cursor': 'c', 'total_records': 5},
        };
      });
      await c.refresh();
      await c.loadMore(); // rejected → restart
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(n, 3);
      expect(c.items.length, 1);
      expect(c.hasError, isFalse);
      await c.loadMore(); // rejected again while restart guard is clear → restarts once more, never spins
      await Future<void>.delayed(Duration.zero);
      expect(n, lessThanOrEqualTo(5));
    });

    test('summary comes from page 1 and is replaced on filter change', () async {
      var call = 0;
      final c = PaginatedListController(endpoint: '/x', pageSize: 1, fetch: (url) async {
        call++;
        final q = Uri.parse('http://x$url').queryParameters;
        return {
          'success': true,
          'data': [{'id': 'r$call'}],
          if (q['cursor'] == null) 'summary': {'avg': q['f'] ?? 'all'},
          'pagination': {'total_records': 3, 'has_next': call < 3, 'next_cursor': 'c$call'},
        };
      });
      await c.refresh();
      expect(c.summary, {'avg': 'all'});
      await c.loadMore(); // later pages carry no summary — keep page-1 summary
      expect(c.summary, {'avg': 'all'});
      await c.setFilters({'f': 'x'});
      expect(c.summary, {'avg': 'x'});
    });

    test('scroll near the bottom triggers loadMore', () async {
      final s = FakeServer(200);
      final c = PaginatedListController(endpoint: '/x', pageSize: 50, fetch: s.fetch);
      await c.refresh();
      c.onScroll(ScrollUpdateNotification(
        metrics: FixedScrollMetrics(minScrollExtent: 0, maxScrollExtent: 1000, pixels: 900,
            viewportDimension: 600, axisDirection: AxisDirection.down, devicePixelRatio: 1),
        context: _FakeContext(),
      ));
      await Future<void>.delayed(Duration.zero);
      expect(s.calls, 2);
    });
  });

  // Live tests go through the app's real ApiClient (token from secure
  // storage, ApiConstants.baseUrl, getRaw). Run with:
  //   flutter test test/paginated_list_controller_test.dart \
  //     --dart-define-from-file=env/test.json --dart-define=CALVIQ_LIVE_API=http://localhost:3000/api
  const live = String.fromEnvironment('CALVIQ_LIVE_API');
  // login of a calviq_test farm with synthetic data (100,000 treatments):
  //   --dart-define=CALVIQ_LIVE_USER=<username>
  const liveUser = String.fromEnvironment('CALVIQ_LIVE_USER', defaultValue: 'perfcursor');
  group('PaginatedListController — live local TEST server via ApiClient', () {
    setUpAll(() async {
      expect(ApiConstants.baseUrl, live, reason: 'run with --dart-define-from-file=env/test.json');
      final login = await http.post(Uri.parse('$live/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'username': liveUser, 'password': '123456'}));
      FlutterSecureStorage.setMockInitialValues({'auth_token': jsonDecode(login.body)['token']});
    });

    test('walks a filtered list to the end through signed cursors', () async {
      final c = PaginatedListController(endpoint: '/treatments', pageSize: 37, includeTotal: true); // default fetch = ApiClient.getRaw
      await c.setFilters({'search': 'P00012'});
      final total = c.total;
      expect(total, greaterThan(37), reason: 'needs several pages');
      while (c.hasNext) {
        await c.loadMore();
        expect(c.hasError, isFalse);
      }
      expect(c.items.length, total);
      expect(c.items.map((e) => e['id']).toSet().length, total, reason: 'no duplicates');
      expect(c.items.every((e) => e['cow_tag'].toString().contains('P00012')), isTrue);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('100k list: total from page 1 is kept on cursor pages', () async {
      final c = PaginatedListController(endpoint: '/treatments', pageSize: 200, includeTotal: true);
      await c.refresh();
      expect(c.total, 100000);
      expect(c.hasNext, isTrue, reason: 'has_more must survive ApiClient');
      for (var i = 0; i < 4; i++) {
        await c.loadMore();
      }
      expect(c.items.length, 1000);
      expect(c.total, 100000, reason: 'cursor pages carry no count');
      expect(c.items.map((e) => e['id']).toSet().length, 1000);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('a tampered cursor is rejected by the server and the list restarts from page 1', () async {
      var calls = 0;
      Future<dynamic> tamper(String url) {
        calls++;
        // corrupt the signature of the first cursor request only
        final bad = calls == 2 ? url.replaceFirst(RegExp(r'cursor=[^&]+'), 'cursor=eyJ2IjoxfQ.forged') : url;
        return ApiClient.getRaw(bad);
      }

      final c = PaginatedListController(endpoint: '/treatments', pageSize: 50, fetch: tamper);
      await c.refresh();
      final firstIds = c.items.map((e) => e['id']).toList();
      await c.loadMore(); // → 400 CURSOR_INVALID → automatic restart
      await Future<void>.delayed(const Duration(seconds: 3));
      expect(c.hasError, isFalse);
      expect(c.items.map((e) => e['id']).toList(), firstIds, reason: 'restarted cleanly from page 1');
      expect(calls, 3, reason: 'page 1, rejected page 2, page 1 again — no loop');
      await c.loadMore();
      expect(c.items.length, 100, reason: 'paging continues normally afterwards');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('treatment summary counts come from the server', () async {
      final counts = await TreatmentApiService.getTreatmentCounts();
      expect(counts['total'], 100000);
      expect(counts['followup'], isNotNull); // exact server COUNT (value depends on the seed)
      expect(counts['withdrawal'], isNotNull);
    });

    test('without includeTotal the server does not count (total = loaded rows)', () async {
      final c = PaginatedListController(endpoint: '/treatments', pageSize: 50);
      await c.refresh();
      expect(c.items.length, 50);
      expect(c.total, 50);
      expect(c.hasNext, isTrue);
    });
  }, skip: live.isEmpty ? 'set --dart-define=CALVIQ_LIVE_API=http://localhost:3000/api' : false);
}

class _FakeContext extends Fake implements BuildContext {}
