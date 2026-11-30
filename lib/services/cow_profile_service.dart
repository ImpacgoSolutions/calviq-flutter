import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../services/auth/api_client.dart';

class CowProfileService {
  /// GET SINGLE COW
  static Future<Map<String, dynamic>> getCow(String cowId) async {
    try {
      final r = await ApiClient.get("${ApiConstants.cows}/$cowId");
      if (r == null) throw Exception('Cow not found');
      return r as Map<String, dynamic>;
    } catch (e) {
      throw Exception("Failed to load cow: $e");
    }
  }

  
  static Future<List<Map<String, dynamic>>> getBlocks() async {
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      if (response == null) return [];
      final List raw = response is List ? response : [];
      return raw.map((b) => <String, dynamic>{
        'id': b['id']?.toString() ?? '',
        'block_name': b['block_name']?.toString() ?? 'Unknown',
        'block_type': b['block_type']?.toString() ?? 'General',
        'capacity': b['capacity'] ?? 0,
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// GET MILK RECORDS
  static Future<List<Map<String, dynamic>>> getMilkRecords(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.cows}/$cowId/milk");
      if (response is List) return response.whereType<Map<String, dynamic>>().toList();
      return [];
    } catch (e) {
      throw Exception("Failed to fetch milk records: $e");
    }
  }

  /// GET HEALTH RECORDS (treatments by cow tag)
  static Future<List<Map<String, dynamic>>> getHealthRecords(String tag) async {
    try {
      final response =
          await ApiClient.get("${ApiConstants.treatments}/cow/$tag");
      if (response is List) {
        return response.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (e) {
      print("Health fetch error: $e");
      return [];
    }
  }

  /// GET FEED RECORDS
  static Future<List<Map<String, dynamic>>> getFeedRecords(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.cows}/$cowId/feed");
      if (response is List) {
        return response.whereType<Map<String, dynamic>>().toList();
      }
      return [];
    } catch (e) {
      debugPrint("Feed fetch error: $e");
      return [];
    }
  }

  /// GET VACCINATIONS FOR A COW (by cow_id)
  static Future<List<Map<String, dynamic>>> getVaccinations(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.vaccinations}?cow_id=$cowId");
      if (response is List) return response.whereType<Map<String, dynamic>>().toList();
      return [];
    } catch (e) {
      debugPrint("Vaccinations fetch error: $e");
      return [];
    }
  }

  /// GET OPERATION NOTES FOR A COW (movement log)
  static Future<List<Map<String, dynamic>>> getOperationNotes(String cowId) async {
    try {
      final response = await ApiClient.get("/operation-notes/cow/$cowId");
      if (response is List) return response.whereType<Map<String, dynamic>>().toList();
      return [];
    } catch (e) {
      debugPrint("Operation notes fetch error: $e");
      return [];
    }
  }

  // ─── Limited ("latest N") variants for profile tabs ─────────────────────
  // Profile tabs only show the newest few rows plus a record count, so these
  // ask the server for `limit=N&include_total=true` (newest first — the
  // default sort of each route) instead of the whole history. If the paged
  // call fails (old server, offline without a cached page) they fall back to
  // the legacy full-list call, keeping the previous behaviour.

  /// Fetches the first page of [endpoint] (newest first) with the total count.
  static Future<RecentRecords> getRecentPage(String endpoint, int limit) async {
    final sep = endpoint.contains('?') ? '&' : '?';
    final body =
        await ApiClient.getRaw('$endpoint${sep}limit=$limit&include_total=true');
    final List raw = body is List
        ? body
        : (body is Map && body['data'] is List ? body['data'] as List : const []);
    final rows = raw.whereType<Map<String, dynamic>>().toList();
    final pagination = body is Map ? body['pagination'] : null;
    final total = pagination is Map ? pagination['total_records'] : null;
    return RecentRecords(
      rows.take(limit).toList(),
      total is num ? total.toInt() : rows.length,
    );
  }

  static Future<RecentRecords> _recentOrLegacy(
    String endpoint,
    int limit,
    Future<List<Map<String, dynamic>>> Function() legacy,
  ) async {
    try {
      return await getRecentPage(endpoint, limit);
    } catch (e) {
      debugPrint("Paged fetch failed for $endpoint, using full list: $e");
      final all = await legacy();
      return RecentRecords(all.take(limit).toList(), all.length);
    }
  }

  /// Latest [limit] milk entries (entry_date DESC) + total count.
  static Future<RecentRecords> getRecentMilkRecords(String cowId,
          {int limit = 20}) =>
      _recentOrLegacy("${ApiConstants.cows}/$cowId/milk", limit,
          () => getMilkRecords(cowId));

  /// Latest [limit] treatments (treatment_date DESC) + total count.
  static Future<RecentRecords> getRecentHealthRecords(String tag,
          {int limit = 20}) =>
      _recentOrLegacy(
          "${ApiConstants.treatments}/cow/${Uri.encodeComponent(tag)}",
          limit,
          () => getHealthRecords(tag));

  /// Latest [limit] feed entries (entry_date DESC) + total count.
  static Future<RecentRecords> getRecentFeedRecords(String cowId,
          {int limit = 20}) =>
      _recentOrLegacy("${ApiConstants.cows}/$cowId/feed", limit,
          () => getFeedRecords(cowId));

  /// Latest [limit] reproduction records (event_date DESC) + total count.
  /// Raw rows — map with ReproductionRecord.fromJson.
  static Future<RecentRecords> getRecentReproductionRecords(String cowId,
          {int limit = 20}) =>
      _recentOrLegacy("/reproduction/cow/$cowId", limit,
          () => _legacyList("/reproduction/cow/$cowId"));

  /// Latest [limit] movements (movement_date DESC) + total count.
  static Future<RecentRecords> getRecentMovements(String cowId,
          {int limit = 10}) =>
      _recentOrLegacy("/movements/cow/$cowId", limit,
          () => _legacyList("/movements/cow/$cowId"));

  static Future<List<Map<String, dynamic>>> _legacyList(String endpoint) async {
    try {
      final r = await ApiClient.get(endpoint);
      if (r is List) return r.whereType<Map<String, dynamic>>().toList();
      return [];
    } catch (_) {
      return [];
    }
  }

  /// All vaccinations of ONE cow. The paged route filters by `cow_id`
  /// (the legacy route ignored it and returned every vaccination on the
  /// farm), so this pages through `?cow_id=..&limit=200` via next_cursor.
  static Future<List<Map<String, dynamic>>> getCowVaccinations(
      String cowId) async {
    try {
      final out = <Map<String, dynamic>>[];
      String? cursor;
      for (var page = 0; page < 50; page++) {
        final c = cursor == null ? '' : '&cursor=${Uri.encodeComponent(cursor)}';
        final body = await ApiClient.getRaw(
            "${ApiConstants.vaccinations}?cow_id=${Uri.encodeComponent(cowId)}&limit=200$c");
        if (body is! Map || body['data'] is! List) break;
        out.addAll((body['data'] as List).whereType<Map<String, dynamic>>());
        final p = body['pagination'];
        cursor = p is Map && p['has_more'] == true ? p['next_cursor']?.toString() : null;
        if (cursor == null || cursor.isEmpty) break;
      }
      return out;
    } catch (e) {
      // Paged call failed: cached copy only (the legacy route ignores cow_id,
      // so a network fallback downloaded the whole vaccinations table).
      debugPrint("Paged vaccinations failed, using cached list: $e");
      final r = await ApiClient.getCachedOnly("${ApiConstants.vaccinations}?cow_id=$cowId");
      final list = r is List ? r : (r is Map && r['data'] is List ? r['data'] as List : const []);
      return list.whereType<Map>().map((m) => Map<String, dynamic>.from(m))
          .where((v) => v['cow_id']?.toString() == cowId).toList();
    }
  }

}

/// The newest rows of a history plus the total number of records.
class RecentRecords {
  const RecentRecords(this.rows, this.total);
  final List<Map<String, dynamic>> rows;
  final int total;

}
