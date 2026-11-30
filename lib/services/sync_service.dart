import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'local_db_service.dart';
import 'auth/auth_service.dart';
import '../utils/constants.dart';

/// Offline write queue.
///
/// Rules (a queued write is something the user saved — it is never thrown away
/// without the user deciding so):
///  • 2xx                     → sent, removed from the queue.
///  • 401 (login expired)     → nothing is dropped: sending stops, [needsLogin]
///                              is set, and the queue is sent after the next login.
///  • 408/425/429/5xx, busy   → temporary: stays pending, retried automatically
///                              (every minute while online, and on reconnect).
///  • other 4xx (400/403/404/409/422…) → the server rejected this write: it is
///                              marked FAILED with the server's reason and kept
///                              (visible on the "Unsent saves" screen: retry or
///                              discard). The writes behind it are still sent.
///  • no network / timeout    → stop, retry on reconnect.
/// Every write carries an `Idempotency-Key` (the same one as the original attempt),
/// so a write the server already processed is never applied twice.
class SyncService {
  static final ValueNotifier<int> pendingCount = ValueNotifier(0);
  static final ValueNotifier<int> failedCount = ValueNotifier(0);
  static final ValueNotifier<bool> needsLogin = ValueNotifier(false);

  // Replaceable for tests.
  static SyncStore store = LocalSyncStore();
  static SyncSender sender = _httpSend;
  static Future<String?> Function() tokenProvider = AuthService.getAuthToken;
  static String Function() baseUrl = () => ApiConstants.baseUrl;

  static bool _flushing = false;
  static Timer? _retryTimer;

  static Future<void> enqueue(String method, String endpoint, dynamic payload,
      {String? idemKey}) async {
    await store.enqueue(method, endpoint, payload, idemKey ?? newIdempotencyKey());
    await refreshCounts();
  }

  static Future<void> initCount() => refreshCounts();

  static Future<void> refreshCounts() async {
    pendingCount.value = await store.pendingCount();
    failedCount.value = await store.failedCount();
  }

  /// Random key for one user action (sent as `Idempotency-Key`).
  static String newIdempotencyKey() {
    final r = Random.secure();
    final bytes = List<int>.generate(18, (_) => r.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  /// After a successful login: send what the account queued (also writes kept
  /// while the previous login had expired).
  static Future<void> onLoggedIn() async {
    needsLogin.value = false;
    await refreshCounts();
    await flushQueue();
  }

  /// Retries pending writes every [every] while [isOnline] — temporary server
  /// errors would otherwise wait for the next reconnect or app start.
  static void startAutoRetry(bool Function() isOnline,
      {Duration every = const Duration(minutes: 1)}) {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(every, (_) {
      if (isOnline() && pendingCount.value > 0 && !needsLogin.value) flushQueue();
    });
  }

  static void stopAutoRetry() {
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  /// User action on a failed write: send it again (with a new key — the server
  /// stored its rejection under the old one, and a rejected write changed nothing).
  static Future<void> retryFailed(int id) async {
    await store.resetForRetry(id, newIdempotencyKey());
    await refreshCounts();
    await flushQueue();
  }

  static Future<void> retryAllFailed() async {
    for (final op in await store.allOps()) {
      if (op['status'] == 'failed') await store.resetForRetry(op['id'] as int, newIdempotencyKey());
    }
    await refreshCounts();
    await flushQueue();
  }

  /// User action: remove a queued write for good.
  static Future<void> discard(int id) async {
    await store.deleteOp(id);
    await refreshCounts();
  }

  static Future<SyncResult> flushQueue() async {
    final result = SyncResult();
    if (_flushing) return result..skipped = true;
    _flushing = true;
    try {
      final token = await tokenProvider();
      if (token == null || token.isEmpty) {
        // logged out: keep everything for this account's next login
        return result..stoppedBy = SyncStop.loginRequired;
      }
      for (final op in await store.pendingOps()) {
        final id = (op['id'] as int?) ?? 0;
        final method = (op['method'] as String?) ?? 'POST';
        final endpoint = (op['endpoint'] as String?) ?? '';
        var key = op['idem_key'] as String?;
        if (key == null || key.isEmpty) {
          key = newIdempotencyKey(); // queued by an older app version
          await store.setIdemKey(id, key);
        }
        final headers = {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
          'Idempotency-Key': key,
        };
        final payload = op['payload'] as String?;
        if (!const {'POST', 'PUT', 'PATCH', 'DELETE'}.contains(method)) {
          await store.markFailed(id, 'Unsupported method $method');
          result.failed++;
          continue;
        }

        final http.Response response;
        try {
          response = await sender(method, Uri.parse('${baseUrl()}$endpoint'), headers, payload)
              .timeout(const Duration(seconds: 15));
        } on SocketException {
          result.stoppedBy = SyncStop.offline;
          break;
        } on TimeoutException {
          result.stoppedBy = SyncStop.offline;
          break;
        } on http.ClientException {
          result.stoppedBy = SyncStop.offline;
          break;
        }

        final s = response.statusCode;
        if (s >= 200 && s < 300) {
          await store.deleteOp(id);
          await store.invalidateCache(basePath(endpoint));
          result.sent++;
        } else if (s == 401) {
          needsLogin.value = true;
          result.stoppedBy = SyncStop.loginRequired;
          break; // keep this and all following writes
        } else if (isTemporary(s, response.body)) {
          await store.recordAttempt(id, describe(s, response.body));
          result.stoppedBy = SyncStop.temporaryError;
          break; // keep order: try again later from here
        } else {
          await store.markFailed(id, describe(s, response.body));
          result.failed++;
        }
      }
    } finally {
      _flushing = false;
      await refreshCounts();
    }
    return result;
  }

  @visibleForTesting
  static bool isTemporary(int status, String body) {
    if (status >= 500 || status == 408 || status == 425 || status == 429) return true;
    if (status == 409) {
      try {
        final d = jsonDecode(body);
        if (d is Map && d['code'] == 'IDEMPOTENCY_IN_PROGRESS') return true;
      } catch (_) {}
    }
    return false;
  }

  /// Short human-readable reason from the server response.
  @visibleForTesting
  static String describe(int status, String body) {
    String? msg;
    try {
      final d = jsonDecode(body);
      if (d is Map) msg = (d['message'] ?? d['error'] ?? d['details'])?.toString();
    } catch (_) {}
    msg ??= switch (status) {
      400 => 'The server did not accept the data',
      403 => 'Not allowed (permission or subscription)',
      404 => 'The record no longer exists',
      409 => 'Conflicts with existing data',
      422 => 'The data is not valid',
      _ => 'Server error',
    };
    return 'HTTP $status: $msg';
  }

  static String basePath(String endpoint) {
    final withoutQuery = endpoint.split('?').first;
    final parts = withoutQuery.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '/${parts[0]}/${parts[1]}';
    return withoutQuery;
  }

  static Future<http.Response> _httpSend(
      String method, Uri uri, Map<String, String> headers, String? body) {
    switch (method) {
      case 'POST':
        return http.post(uri, headers: headers, body: body);
      case 'PUT':
        return http.put(uri, headers: headers, body: body);
      case 'PATCH':
        return http.patch(uri, headers: headers, body: body);
      default:
        return http.delete(uri, headers: headers);
    }
  }
}

typedef SyncSender = Future<http.Response> Function(
    String method, Uri uri, Map<String, String> headers, String? body);

enum SyncStop { none, offline, loginRequired, temporaryError }

class SyncResult {
  int sent = 0;
  int failed = 0;
  bool skipped = false;
  SyncStop stoppedBy = SyncStop.none;
}

/// Where queued writes live (SQLite on the device; in memory in tests).
abstract class SyncStore {
  Future<void> enqueue(String method, String endpoint, dynamic payload, String idemKey);
  Future<List<Map<String, dynamic>>> pendingOps();
  Future<List<Map<String, dynamic>>> allOps();
  Future<void> deleteOp(int id);
  Future<void> markFailed(int id, String error);
  Future<void> recordAttempt(int id, String error);
  Future<void> setIdemKey(int id, String key);
  Future<void> resetForRetry(int id, String newKey);
  Future<int> pendingCount();
  Future<int> failedCount();
  Future<void> invalidateCache(String prefix);
}

class LocalSyncStore implements SyncStore {
  @override
  Future<void> enqueue(String method, String endpoint, dynamic payload, String idemKey) =>
      LocalDbService.enqueue(method, endpoint, payload, idemKey: idemKey);
  @override
  Future<List<Map<String, dynamic>>> pendingOps() => LocalDbService.getPendingOps();
  @override
  Future<List<Map<String, dynamic>>> allOps() => LocalDbService.getAllOps();
  @override
  Future<void> deleteOp(int id) => LocalDbService.deleteOp(id);
  @override
  Future<void> markFailed(int id, String error) => LocalDbService.markFailed(id, error);
  @override
  Future<void> recordAttempt(int id, String error) => LocalDbService.recordAttempt(id, error);
  @override
  Future<void> setIdemKey(int id, String key) => LocalDbService.setIdemKey(id, key);
  @override
  Future<void> resetForRetry(int id, String newKey) => LocalDbService.resetForRetry(id, newKey);
  @override
  Future<int> pendingCount() => LocalDbService.getPendingCount();
  @override
  Future<int> failedCount() => LocalDbService.getFailedCount();
  @override
  Future<void> invalidateCache(String prefix) => LocalDbService.invalidateCacheByPrefix(prefix);
}
