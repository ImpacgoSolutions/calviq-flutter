import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:calviq/services/sync_service.dart';

/// In-memory queue with the same semantics as the SQLite store.
class MemStore implements SyncStore {
  final ops = <Map<String, dynamic>>[];
  int _id = 0;
  final invalidated = <String>[];

  @override
  Future<void> enqueue(String method, String endpoint, dynamic payload, String idemKey) async {
    ops.add({
      'id': ++_id, 'method': method, 'endpoint': endpoint,
      'payload': payload == null ? null : jsonEncode(payload),
      'created_at': DateTime.now().millisecondsSinceEpoch, 'retry_count': 0,
      'status': 'pending', 'last_error': null, 'idem_key': idemKey,
    });
  }

  Map<String, dynamic> _op(int id) => ops.firstWhere((o) => o['id'] == id);
  @override
  Future<List<Map<String, dynamic>>> pendingOps() async =>
      ops.where((o) => o['status'] == 'pending').map((o) => Map<String, dynamic>.from(o)).toList();
  @override
  Future<List<Map<String, dynamic>>> allOps() async => ops.map((o) => Map<String, dynamic>.from(o)).toList();
  @override
  Future<void> deleteOp(int id) async => ops.removeWhere((o) => o['id'] == id);
  @override
  Future<void> markFailed(int id, String error) async => _op(id)
    ..['status'] = 'failed'
    ..['last_error'] = error;
  @override
  Future<void> recordAttempt(int id, String error) async => _op(id)
    ..['retry_count'] = (_op(id)['retry_count'] as int) + 1
    ..['last_error'] = error;
  @override
  Future<void> setIdemKey(int id, String key) async => _op(id)['idem_key'] = key;
  @override
  Future<void> resetForRetry(int id, String newKey) async => _op(id)
    ..['status'] = 'pending'
    ..['retry_count'] = 0
    ..['last_error'] = null
    ..['idem_key'] = newKey;
  @override
  Future<int> pendingCount() async => ops.where((o) => o['status'] == 'pending').length;
  @override
  Future<int> failedCount() async => ops.where((o) => o['status'] == 'failed').length;
  @override
  Future<void> invalidateCache(String prefix) async => invalidated.add(prefix);
}

/// Fake server: answers by endpoint; records every request it receives.
class FakeServer {
  final requests = <({String method, String path, Map<String, String> headers, String? body})>[];
  final Map<String, dynamic> answers = {}; // path -> int status | Exception | List of those (one per call)
  final _calls = <String, int>{};

  Future<http.Response> send(String method, Uri uri, Map<String, String> headers, String? body) async {
    requests.add((method: method, path: uri.path, headers: headers, body: body));
    var a = answers[uri.path] ?? 200;
    if (a is List) {
      final n = _calls[uri.path] = (_calls[uri.path] ?? 0) + 1;
      a = a[(n - 1).clamp(0, a.length - 1)];
    }
    if (a is Exception) throw a;
    final status = a as int;
    final body0 = switch (status) {
      409 => jsonEncode({'code': 'IDEMPOTENCY_IN_PROGRESS'}),
      400 => jsonEncode({'message': 'cowId and date required'}),
      _ => jsonEncode({'success': status < 400}),
    };
    return http.Response(body0, status);
  }
}

void main() {
  late MemStore store;
  late FakeServer server;
  String? token;

  setUp(() {
    store = MemStore();
    server = FakeServer();
    token = 'tok';
    SyncService.store = store;
    SyncService.sender = server.send;
    SyncService.tokenProvider = () async => token;
    SyncService.baseUrl = () => 'http://api.test/api';
    SyncService.needsLogin.value = false;
  });

  Future<void> queue(String method, String endpoint, [Map<String, dynamic>? body]) =>
      SyncService.enqueue(method, endpoint, body);

  test('sends queued writes in order with their idempotency keys, then removes them', () async {
    await queue('POST', '/milk', {'cowId': 'c1', 'date': '2026-11-27'});
    await queue('PUT', '/cows/c1', {'status': 'Dry'});
    final keys = store.ops.map((o) => o['idem_key']).toList();
    final r = await SyncService.flushQueue();
    expect(r.sent, 2);
    expect(store.ops, isEmpty);
    expect(server.requests.map((q) => '${q.method} ${q.path}'), ['POST /api/milk', 'PUT /api/cows/c1']);
    expect(server.requests.map((q) => q.headers['Idempotency-Key']), keys);
    expect(server.requests.first.headers['Authorization'], 'Bearer tok');
    expect(SyncService.pendingCount.value, 0);
    expect(store.invalidated, ['/milk', '/cows/c1']);
  });

  test('login expired (401): NOTHING is dropped; sent after the next login', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    await queue('POST', '/tasks', {'title': 'x'});
    server.answers['/api/milk'] = [401, 200];
    final r = await SyncService.flushQueue();
    expect(r.stoppedBy, SyncStop.loginRequired);
    expect(SyncService.needsLogin.value, isTrue);
    expect(store.ops.length, 2, reason: 'both writes kept');
    expect(store.ops.every((o) => o['status'] == 'pending'), isTrue);
    await SyncService.onLoggedIn();
    expect(SyncService.needsLogin.value, isFalse);
    expect(store.ops, isEmpty, reason: 'sent after login');
  });

  test('logged out (no token): queue untouched', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    token = null;
    final r = await SyncService.flushQueue();
    expect(r.stoppedBy, SyncStop.loginRequired);
    expect(server.requests, isEmpty);
    expect(store.ops.length, 1);
  });

  test('server errors (5xx) are temporary: kept pending however often they fail', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    server.answers['/api/milk'] = 503;
    for (var i = 0; i < 6; i++) {
      final r = await SyncService.flushQueue();
      expect(r.stoppedBy, SyncStop.temporaryError);
    }
    expect(store.ops.single['status'], 'pending', reason: 'never dropped (old code deleted it after 3)');
    expect(store.ops.single['retry_count'], 6);
    server.answers['/api/milk'] = 200;
    await SyncService.flushQueue();
    expect(store.ops, isEmpty);
  });

  test('temporary error keeps the order: later writes wait behind it', () async {
    await queue('POST', '/cows', {'tag_number': 'A1'});
    await queue('POST', '/milk', {'cowId': 'c1'});
    server.answers['/api/cows'] = [500, 201];
    await SyncService.flushQueue();
    expect(server.requests.map((q) => q.path), ['/api/cows'], reason: 'milk not sent before the cow');
    await SyncService.flushQueue();
    expect(store.ops, isEmpty);
  });

  test('IDEMPOTENCY_IN_PROGRESS (409) is temporary, other 409s are rejections', () async {
    expect(SyncService.isTemporary(409, jsonEncode({'code': 'IDEMPOTENCY_IN_PROGRESS'})), isTrue);
    expect(SyncService.isTemporary(409, jsonEncode({'message': 'duplicate tag'})), isFalse);
    expect(SyncService.isTemporary(429, ''), isTrue);
    expect(SyncService.isTemporary(404, ''), isFalse);
  });

  test('rejected write (4xx) is marked FAILED with the reason, kept, and does not block the rest', () async {
    await queue('POST', '/milk', {'cowId': ''});
    await queue('POST', '/tasks', {'title': 'x'});
    server.answers['/api/milk'] = 400;
    final r = await SyncService.flushQueue();
    expect(r.failed, 1);
    expect(r.sent, 1);
    final f = store.ops.single;
    expect(f['status'], 'failed');
    expect(f['last_error'], 'HTTP 400: cowId and date required');
    expect(SyncService.failedCount.value, 1);
    expect(SyncService.pendingCount.value, 0);
    // failed writes are not re-sent automatically
    await SyncService.flushQueue();
    expect(server.requests.where((q) => q.path == '/api/milk').length, 1);
  });

  test('Retry on a failed write sends it again with a NEW key; Discard removes it', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    await queue('POST', '/milk', {'cowId': 'c2'});
    server.answers['/api/milk'] = [403, 403, 200];
    await SyncService.flushQueue();
    expect(SyncService.failedCount.value, 2);
    final first = store.ops.first;
    final oldKey = first['idem_key'];
    await SyncService.retryFailed(first['id'] as int);
    expect(server.requests.last.headers['Idempotency-Key'], isNot(oldKey));
    expect(store.ops.length, 1, reason: 'retried write accepted');
    await SyncService.discard(store.ops.single['id'] as int);
    expect(store.ops, isEmpty);
    expect(SyncService.failedCount.value, 0);
  });

  test('no network / timeout: stop and keep everything', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    server.answers['/api/milk'] = [const SocketException('down'), TimeoutException('slow'), 200];
    expect((await SyncService.flushQueue()).stoppedBy, SyncStop.offline);
    expect((await SyncService.flushQueue()).stoppedBy, SyncStop.offline);
    expect(store.ops.single['status'], 'pending');
    expect(store.ops.single['retry_count'], 0, reason: 'offline is not an attempt');
    await SyncService.flushQueue();
    expect(store.ops, isEmpty);
  });

  test('the replay of a timed-out write uses the key of the original attempt', () async {
    // ApiClient: request timed out → queued with the key it already sent
    await SyncService.enqueue('POST', '/cows', {'tag_number': 'A1'}, idemKey: 'original-key-123');
    await SyncService.flushQueue();
    expect(server.requests.single.headers['Idempotency-Key'], 'original-key-123');
  });

  test('writes queued by an older app version (no key) get one, and keep it', () async {
    await queue('POST', '/milk', {'cowId': 'c1'});
    store.ops.single['idem_key'] = null;
    server.answers['/api/milk'] = [500, 200];
    await SyncService.flushQueue();
    final assigned = store.ops.single['idem_key'];
    expect(assigned, isNotNull);
    await SyncService.flushQueue();
    expect(server.requests.map((q) => q.headers['Idempotency-Key']).toSet(), {assigned}, reason: 'same key on retry');
  });

  test('keys are random and valid for the server (8–100 chars, URL-safe)', () {
    final keys = List.generate(200, (_) => SyncService.newIdempotencyKey());
    expect(keys.toSet().length, 200);
    expect(keys.every((k) => RegExp(r'^[A-Za-z0-9_-]{8,100}$').hasMatch(k)), isTrue);
  });
}
