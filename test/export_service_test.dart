// Tests for the asynchronous export flow (REPORT_EXPORT_AUDIT.md §3.7):
// ExportsController (status updates, polling, retry, cancel),
// ExportRequestGuard (no duplicate submissions) and the request body helpers.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:calviq/services/auth/api_client.dart';
import 'package:calviq/services/export_service.dart';
import 'package:calviq/services/paginated_list_controller.dart';

Map<String, dynamic> job(String id, String status,
        {int progress = 0, Map<String, dynamic>? params, String type = 'milk_entries', String format = 'xlsx'}) =>
    {
      'job_id': id,
      'report_type': type,
      'report_title': 'Milk Entries',
      'format': format,
      'status': status,
      'progress': progress,
      'params': params ?? {'start_date': '2026-11-01', 'end_date': '2026-11-27'},
    };

/// Fake server: GET /exports history + per-job status.
class FakeExports {
  FakeExports(List<Map<String, dynamic>> jobs) {
    for (final j in jobs) {
      this.jobs[j['job_id'] as String] = j;
      order.add(j['job_id'] as String);
    }
  }
  final Map<String, Map<String, dynamic>> jobs = {};
  final List<String> order = [];
  final List<String> fetched = [];
  final List<Map<String, dynamic>> created = [];
  int listCalls = 0;
  Completer<void>? createGate;

  Future<dynamic> list(String url) async {
    listCalls++;
    return {
      'success': true,
      'data': order.map((id) => jobs[id]).toList(),
      'pagination': {'limit': 20, 'has_more': false, 'next_cursor': null},
    };
  }

  Future<Map<String, dynamic>> fetch(String id) async {
    fetched.add(id);
    return Map<String, dynamic>.from(jobs[id]!);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    created.add(body);
    if (createGate != null) await createGate!.future;
    final id = 'new${created.length}';
    final j = {
      ...job(id, 'queued', type: body['report_type'] as String, format: body['format'] as String),
      'params': {
        if (body['start_date'] != null) 'start_date': body['start_date'],
        if (body['end_date'] != null) 'end_date': body['end_date'],
        if (body['filters'] != null) 'filters': body['filters'],
      },
    };
    jobs[id] = j;
    return j;
  }

  Future<Map<String, dynamic>> cancel(String id) async {
    final j = jobs[id]!;
    if (!ExportStatus.isActive(j)) {
      throw ApiException('NOT_CANCELLABLE', 'The export is already ${j['status']}.', 409);
    }
    jobs[id] = {...j, 'status': 'cancelled'};
    return jobs[id]!;
  }
}

ExportsController controllerFor(FakeExports s, {Duration poll = const Duration(milliseconds: 20)}) =>
    ExportsController(
      list: PaginatedListController(endpoint: '/exports', pageSize: 20, fetch: s.list),
      fetchJob: s.fetch,
      createJob: s.create,
      cancelJob: s.cancel,
      pollInterval: poll,
    );

void main() {
  group('ExportsController', () {
    test('no polling when nothing is queued or processing', () async {
      final s = FakeExports([job('a', 'completed'), job('b', 'failed')]);
      final c = controllerFor(s);
      await c.refresh();
      expect(c.items.length, 2);
      expect(c.hasActive, isFalse);
      expect(c.isPolling, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(s.fetched, isEmpty);
      c.dispose();
    });

    test('status transitions queued → processing → completed, then polling stops', () async {
      final s = FakeExports([job('a', 'queued'), job('b', 'completed')]);
      final c = controllerFor(s, poll: const Duration(hours: 1)); // drive manually
      await c.refresh();
      expect(c.isPolling, isTrue);

      s.jobs['a'] = job('a', 'processing', progress: 40);
      await c.pollOnce();
      expect(c.items.first['status'], 'processing');
      expect(c.items.first['progress'], 40);
      expect(s.fetched, ['a'], reason: 'only active jobs are re-fetched');
      expect(c.isPolling, isTrue);

      s.jobs['a'] = {...job('a', 'completed', progress: 100), 'row_count': 1234, 'file_size': 2048};
      await c.pollOnce();
      expect(c.items.first['status'], 'completed');
      expect(c.items.first['row_count'], 1234);
      expect(c.items.length, 2, reason: 'replaced in place, order kept');
      expect(c.items.first['job_id'], 'a');
      expect(c.hasActive, isFalse);
      expect(c.isPolling, isFalse);
      expect(s.listCalls, 1, reason: 'polling never reloads the whole list');
      c.dispose();
    });

    test('timer polls periodically and stops by itself', () async {
      final s = FakeExports([job('a', 'processing', progress: 10)]);
      final c = controllerFor(s);
      await c.refresh();
      expect(c.isPolling, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(s.fetched, isNotEmpty);
      s.jobs['a'] = job('a', 'failed');
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(c.items.first['status'], 'failed');
      expect(c.isPolling, isFalse);
      final n = s.fetched.length;
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(s.fetched.length, n, reason: 'no requests once nothing is active');
      c.dispose();
    });

    test('dispose cancels the polling timer', () async {
      final s = FakeExports([job('a', 'queued')]);
      final c = controllerFor(s);
      await c.refresh();
      expect(c.isPolling, isTrue);
      c.dispose();
      final n = s.fetched.length;
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(s.fetched.length, n);
    });

    test('retry posts the same report type, format and params', () async {
      final params = {
        'start_date': '2026-10-01',
        'end_date': '2026-10-31',
        'filters': {'cow_id': '11111111-1111-1111-1111-111111111111'},
      };
      final s = FakeExports([job('a', 'expired', params: params, type: 'treatments', format: 'csv')]);
      final c = controllerFor(s, poll: const Duration(hours: 1));
      await c.refresh();
      final created = await c.retry(c.items.first);
      expect(created, isNotNull);
      expect(s.created.single, {
        'report_type': 'treatments',
        'format': 'csv',
        'start_date': '2026-10-01',
        'end_date': '2026-10-31',
        'filters': {'cow_id': '11111111-1111-1111-1111-111111111111'},
      });
      expect(c.items.first['job_id'], 'new1', reason: 'new job shown on top');
      expect(c.items.length, 2);
      expect(c.isPolling, isTrue, reason: 'the new job is queued');
      c.dispose();
    });

    test('retry ignores a second tap while the first is in flight', () async {
      final s = FakeExports([job('a', 'failed')]);
      final c = controllerFor(s, poll: const Duration(hours: 1));
      await c.refresh();
      s.createGate = Completer<void>();
      final first = c.retry(c.items.first);
      expect(c.isBusy('a'), isTrue);
      final second = await c.retry(c.items.first);
      expect(second, isNull);
      s.createGate!.complete();
      expect(await first, isNotNull);
      expect(s.created.length, 1);
      expect(c.isBusy('a'), isFalse);
      c.dispose();
    });

    test('cancel replaces the job in place; errors propagate', () async {
      final s = FakeExports([job('a', 'processing', progress: 50), job('b', 'completed')]);
      final c = controllerFor(s, poll: const Duration(hours: 1));
      await c.refresh();
      await c.cancel(c.items.first);
      expect(c.items.first['status'], 'cancelled');
      expect(c.isPolling, isFalse);
      await expectLater(c.cancel(c.items[1]), throwsA(isA<ApiException>()));
      c.dispose();
    });

    test('refresh drops local overrides and reloads', () async {
      final s = FakeExports([job('a', 'queued')]);
      final c = controllerFor(s, poll: const Duration(hours: 1));
      await c.refresh();
      s.jobs['a'] = job('a', 'completed');
      await c.refresh();
      expect(c.items.single['status'], 'completed');
      expect(c.isPolling, isFalse);
      c.dispose();
    });
  });

  group('ExportRequestGuard', () {
    test('blocks duplicate submissions while in flight', () async {
      final g = ExportRequestGuard();
      final gate = Completer<String>();
      var calls = 0;
      final first = g.run(() {
        calls++;
        return gate.future;
      });
      expect(g.busy, isTrue);
      expect(await g.run(() async {
        calls++;
        return 'dup';
      }), isNull);
      gate.complete('ok');
      expect(await first, 'ok');
      expect(calls, 1);
      expect(g.busy, isFalse);
    });

    test('is released after an error', () async {
      final g = ExportRequestGuard();
      await expectLater(g.run<void>(() async => throw ApiException('TOO_MANY_EXPORTS', 'wait', 429)),
          throwsA(isA<ApiException>()));
      expect(g.busy, isFalse);
      expect(await g.run(() async => 1), 1);
    });
  });

  group('ExportService helpers', () {
    test('buildBody formats dates and keeps only supported filters', () {
      final b = ExportService.buildBody(
        reportType: 'health_issues',
        format: 'csv',
        start: DateTime(2026, 1, 5),
        end: DateTime(2026, 2, 9),
        filters: {'priority': 'High', 'issueType': 'Udder', 'empty': ' '},
        supportedFilters: {'priority'},
      );
      expect(b, {
        'report_type': 'health_issues',
        'format': 'csv',
        'start_date': '2026-01-05',
        'end_date': '2026-02-09',
        'filters': {'priority': 'High'},
      });
    });

    test('retryBody omits missing params', () {
      expect(ExportService.retryBody({'report_type': 'tasks', 'format': 'xlsx', 'params': {}}),
          {'report_type': 'tasks', 'format': 'xlsx'});
    });

    test('friendlyError surfaces server messages for 429 / 400', () {
      expect(ExportService.friendlyError(ApiException('TOO_MANY_EXPORTS', 'At most 5 exports', 429)),
          'At most 5 exports');
      expect(ExportService.friendlyError(ApiException('INVALID_FILTER', 'filter x is not supported', 400)),
          'filter x is not supported');
      expect(ExportService.friendlyError(Exception('boom')), 'boom');
    });

    test('status helpers', () {
      expect(ExportStatus.isActive(job('a', 'queued')), isTrue);
      expect(ExportStatus.isActive(job('a', 'processing')), isTrue);
      expect(ExportStatus.isActive(job('a', 'completed')), isFalse);
      for (final s in ['failed', 'cancelled', 'expired']) {
        expect(ExportStatus.isRetryable(job('a', s)), isTrue);
      }
      expect(ExportStatus.isRetryable(job('a', 'completed')), isFalse);
    });
  });
}
