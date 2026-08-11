import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:dfms/utils/constants.dart';
import 'package:dfms/services/local_db_service.dart';
import 'package:dfms/services/sync_service.dart';
import 'auth_service.dart';

class ApiClient {
  static const _timeout = Duration(seconds: 12);

  // ── Headers ─────────────────────────────────────────────────────────────────

  static Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService.getAuthToken();
    final headers = {'Content-Type': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  // ── Public methods ───────────────────────────────────────────────────────────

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

  static Future<dynamic> post(String endpoint, dynamic body) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http
          .post(url, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('POST', endpoint, body);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<dynamic> put(String endpoint, dynamic body) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http
          .put(url, headers: headers, body: jsonEncode(body))
          .timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('PUT', endpoint, body);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<Map<String, dynamic>?> patch(
      String endpoint, Map<String, dynamic> body) async {
    try {
      final token = await AuthService.getAuthToken();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      ).timeout(_timeout);
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        _invalidateRelatedCache(endpoint);
        return decoded as Map<String, dynamic>?;
      }
      throw Exception(
          (decoded is Map ? decoded['message'] : null) ?? 'Request failed');
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('PATCH', endpoint, body);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  static Future<dynamic> delete(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
      final response =
          await http.delete(url, headers: headers).timeout(_timeout);
      final result = _handleResponse(response);
      _invalidateRelatedCache(endpoint);
      return result;
    } catch (e) {
      if (_isNetworkError(e)) {
        await SyncService.enqueue('DELETE', endpoint, null);
        return {'queued': true, 'offline': true};
      }
      rethrow;
    }
  }

  // ── Internal helpers ─────────────────────────────────────────────────────────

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
