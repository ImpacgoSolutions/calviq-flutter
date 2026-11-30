import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:calviq/utils/constants.dart';
import 'package:calviq/services/local_db_service.dart';
import 'package:calviq/services/sync_service.dart';
import 'auth_service.dart';

/// An API error with the server's machine-readable `code`
/// (e.g. `CURSOR_INVALID`, `INVALID_PAGINATION`).
class ApiException implements Exception {
  ApiException(this.code, this.message, this.statusCode);
  final String code;
  final String message;
  final int statusCode;
  @override
  String toString() => 'ApiException($code): $message';
}

class ApiClient {
  static const _timeout = Duration(seconds: 12);

  // ── Headers ─────────────────────────────────────────────────────────────────

  static Future<Map<String, String>> _getHeaders({String? idemKey}) async {
    final token = await AuthService.getAuthToken();
    final headers = {'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    // One key per user action: if this request times out but the server did
    // process it, the queued replay (same key) is answered from the server's
    // record instead of creating the data twice.
    if (idemKey != null) headers['Idempotency-Key'] = idemKey;
    return headers;
  }

  // ── Public methods ───────────────────────────────────────────────────────────

  /// The last cached response of [endpoint] (as [get] stored it), without any
  /// network request; null if never cached. Used as the fallback when a paged
  /// request fails, instead of re-downloading the whole legacy list.
  static Future<dynamic> getCachedOnly(String endpoint) async {
    try {
      return await LocalDbService.getCachedResponse(endpoint);
    } catch (_) {
      return null;
    }
  }

  static Future<dynamic> get(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response =
          await http.get(url, headers: headers).timeout(_timeout);
      final result = _handleResponse(response);
      await LocalDbService.cacheResponse(endpoint, result);
      // Keep dedicated blocks table in sync (survives cache invalidation)
      if (endpoint == ApiConstants.blocks && result != null) {
        final List raw = result is List
            ? result
            : (result is Map ? (result['data'] as List? ?? []) : []);
        if (raw.isNotEmpty) await LocalDbService.saveBlocks(raw);
      }
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        // For /blocks: prefer dedicated table — response_cache gets wiped on sync
        if (endpoint == ApiConstants.blocks) {
          final blocks = await LocalDbService.getCachedBlocks();
          if (blocks.isNotEmpty) return blocks;
        }
        final cached = await LocalDbService.getCachedResponse(endpoint);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  /// Like [get] but returns the complete JSON body instead of unwrapping
  /// `{success, data}` to `data`. Paginated list calls need this to read the
  /// `pagination` block (total_records, has_next, next_cursor). Same auth and
  /// offline-cache behaviour as [get].
  static Future<dynamic> getRaw(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response =
          await http.get(url, headers: headers).timeout(_timeout);
      // Pagination errors carry a machine-readable `code` (e.g. CURSOR_INVALID)
      // so list controllers can react (restart from page 1) instead of failing.
      if (response.statusCode == 400) {
        try {
          final body = jsonDecode(response.body);
          if (body is Map && body['code'] is String) {
            throw ApiException(body['code'] as String,
                (body['message'] ?? 'Bad request').toString(), 400);
          }
        } on FormatException catch (_) {}
      }
      _handleResponse(response); // same status / success:false handling
      final decoded = response.body.isEmpty ? null : jsonDecode(response.body);
      await LocalDbService.cacheResponse('raw:$endpoint', decoded);
      return decoded;
    } catch (e) {
      if (_isNetworkError(e)) {
        final cached = await LocalDbService.getCachedResponse('raw:$endpoint');
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  static Future<dynamic> post(String endpoint, dynamic body) async {
    final idemKey = SyncService.newIdempotencyKey();
    try {
      final headers = await _getHeaders(idemKey: idemKey);
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http
          .post(url, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('POST', endpoint, body, idemKey: idemKey);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<dynamic> put(String endpoint, dynamic body) async {
    final idemKey = SyncService.newIdempotencyKey();
    try {
      final headers = await _getHeaders(idemKey: idemKey);
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http
          .put(url, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('PUT', endpoint, body, idemKey: idemKey);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<Map<String, dynamic>?> patch(
      String endpoint, Map<String, dynamic> body) async {
    final idemKey = SyncService.newIdempotencyKey();
    try {
      final headers = await _getHeaders(idemKey: idemKey);
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http.patch(
        url,
        headers: headers,
        body: jsonEncode(body),
      ).timeout(_timeout);
      if (response.statusCode == 200) {
        _invalidateRelatedCache(endpoint);
        if (response.body.isEmpty) return null;
        return jsonDecode(response.body) as Map<String, dynamic>?;
      }
      final decoded = response.body.isNotEmpty ? jsonDecode(response.body) : null;
      throw Exception(
          (decoded is Map ? decoded['message'] : null) ?? 'Request failed');
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('PATCH', endpoint, body, idemKey: idemKey);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    final idemKey = SyncService.newIdempotencyKey();
    try {
      final headers = await _getHeaders(idemKey: idemKey);
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response =
          await http.delete(url, headers: headers).timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('DELETE', endpoint, null, idemKey: idemKey);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  /// Online-only JSON request that returns the complete decoded body and
  /// throws [ApiException] with the server's `code` / `message` on any
  /// non-2xx status. Unlike [post] / [delete] it never queues the request
  /// for offline sync (used for actions that must not be replayed later,
  /// e.g. creating or cancelling a report export).
  static Future<Map<String, dynamic>> request(String method, String endpoint,
      {Object? body}) async {
    final headers = await _getHeaders();
    final req = http.Request(method, Uri.parse('${ApiConstants.baseUrl}$endpoint'))
      ..headers.addAll(headers);
    if (body != null) req.body = jsonEncode(body);
    final client = http.Client();
    final http.Response response;
    try {
      final streamed = await client.send(req).timeout(_timeout);
      response = await http.Response.fromStream(streamed).timeout(_timeout);
    } finally {
      client.close();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiError(response.statusCode, response.body);
    }
    final decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    if (decoded is Map && decoded['success'] == false) {
      throw _apiError(response.statusCode, response.body);
    }
    return decoded is Map ? Map<String, dynamic>.from(decoded) : {'data': decoded};
  }

  /// Streams the response of a GET to [savePath] (same auth headers as the
  /// other calls). Throws [ApiException] with the server's code/message
  /// (e.g. `NOT_READY`, `GONE`) when the status is not 200.
  static Future<File> download(String endpoint, String savePath) async {
    final headers = await _getHeaders();
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse('${ApiConstants.baseUrl}$endpoint'))
        ..headers.addAll(headers);
      final streamed = await client.send(req).timeout(const Duration(seconds: 30));
      if (streamed.statusCode != 200) {
        final body = await streamed.stream.bytesToString();
        throw _apiError(streamed.statusCode, body);
      }
      final file = File(savePath);
      await file.parent.create(recursive: true);
      final sink = file.openWrite();
      try {
        await streamed.stream.pipe(sink);
      } catch (e) {
        try { await file.delete(); } catch (_) {}
        rethrow;
      }
      return file;
    } finally {
      client.close();
    }
  }

  // ── Internal helpers ─────────────────────────────────────────────────────────

  static ApiException _apiError(int status, String body) {
    String code = 'HTTP_$status';
    String? message;
    try {
      final decoded = body.isEmpty ? null : jsonDecode(body);
      if (decoded is Map) {
        if (decoded['code'] is String) code = decoded['code'] as String;
        message = (decoded['message'] ?? decoded['error'])?.toString();
      }
    } on FormatException catch (_) {}
    message ??= switch (status) {
      401 => 'Authentication failed. Please login again.',
      403 => 'Access denied.',
      404 => 'Resource not found.',
      _ => 'API Error: $status',
    };
    return ApiException(code, message, status);
  }

  static dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded.containsKey('success')) {
        if (decoded['success'] == true) {
          return decoded['data'] ?? decoded;
        }
        throw Exception(decoded['message'] ?? 'API Error');
      }
      return decoded;
    }
    if (response.statusCode == 401) {
      throw Exception('Authentication failed. Please login again.');
    }
    if (response.statusCode == 403) throw Exception('Access denied.');
    if (response.statusCode == 404) throw Exception('Resource not found.');
    throw Exception('API Error: ${response.statusCode}');
  }

  static bool _isNetworkError(Object e) {
    if (e is SocketException) return true;
    if (e is TimeoutException) return true;
    if (e is http.ClientException) return true;
    final msg = e.toString();
    return msg.contains('Connection refused') ||
        msg.contains('Failed host lookup') ||
        msg.contains('Network is unreachable') ||
        msg.contains('Connection reset');
  }

  static void _invalidateRelatedCache(String endpoint) {
    final base = endpoint.split('?').first;
    final parts =
        base.split('/').where((p) => p.isNotEmpty).toList();
    final prefix = parts.length >= 2
        ? '/${parts[0]}/${parts[1]}'
        : base;
    // Fire and forget — no need to await cache invalidation
    LocalDbService.invalidateCacheByPrefix(prefix);
  }
}
