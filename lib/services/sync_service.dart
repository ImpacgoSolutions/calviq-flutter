import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'local_db_service.dart';
import 'auth/auth_service.dart';
import '../utils/constants.dart';

class SyncService {
  static final ValueNotifier<int> pendingCount = ValueNotifier(0);
  static bool _flushing = false;

  static Future<void> enqueue(
      String method, String endpoint, dynamic payload) async {
    await LocalDbService.enqueue(method, endpoint, payload);
    await _refreshCount();
  }

  static Future<void> initCount() => _refreshCount();

  static Future<void> _refreshCount() async {
    pendingCount.value = await LocalDbService.getPendingCount();
  }

  static Future<void> flushQueue() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final token = await AuthService.getAuthToken();
      if (token == null || token.isEmpty) return;

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final ops = await LocalDbService.getPendingOps();

      for (final op in ops) {
        final id = (op['id'] as int?) ?? 0;
        final method = op['method'] as String? ?? 'POST';
        final endpoint = op['endpoint'] as String? ?? '';
        final payloadStr = op['payload'] as String?;
        final payload = payloadStr != null ? jsonDecode(payloadStr) : null;
        final retries = (op['retry_count'] as int?) ?? 0;

        if (retries >= 3) {
          await LocalDbService.deleteOp(id);
          continue;
        }

        try {
          final uri = Uri.parse('${ApiConstants.baseUrl}$endpoint');
          final body = payload != null ? jsonEncode(payload) : null;
          http.Response response;

          switch (method) {
            case 'POST':
              response = await http
                  .post(uri, headers: headers, body: body)
                  .timeout(const Duration(seconds: 15));
            case 'PUT':
              response = await http
                  .put(uri, headers: headers, body: body)
                  .timeout(const Duration(seconds: 15));
            case 'PATCH':
              response = await http
                  .patch(uri, headers: headers, body: body)
                  .timeout(const Duration(seconds: 15));
            case 'DELETE':
              response = await http
                  .delete(uri, headers: headers)
                  .timeout(const Duration(seconds: 15));
            default:
              await LocalDbService.deleteOp(id);
              continue;
          }

          if (response.statusCode >= 200 && response.statusCode < 300) {
            await LocalDbService.deleteOp(id);
            // Invalidate cache for affected resource
            await LocalDbService.invalidateCacheByPrefix(
                _basePath(endpoint));
          } else if (response.statusCode == 401 ||
              response.statusCode == 403 ||
              response.statusCode == 422) {
            // Unrecoverable — drop it
            await LocalDbService.deleteOp(id);
          } else {
            await LocalDbService.incrementRetry(id);
            break;
          }
        } on SocketException {
          break; // Network still down — stop flushing
        } on TimeoutException {
          break;
        } catch (_) {
          await LocalDbService.incrementRetry(id);
          break;
        }
      }
    } finally {
      _flushing = false;
      await _refreshCount();
    }
  }

  static String _basePath(String endpoint) {
    final withoutQuery = endpoint.split('?').first;
    final parts = withoutQuery.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '/${parts[0]}/${parts[1]}';
    return withoutQuery;
  }
}
