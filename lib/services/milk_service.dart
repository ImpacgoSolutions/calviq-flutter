// ApiClient._handleResponse unwraps {success:true, data:X} → returns X directly.
// So r from ApiClient.get/post/put/delete is already the `data` value.
import '../services/auth/api_client.dart';

class MilkService {
  static Future<Map<String, dynamic>> logMilk({
    required String cowId,
    required String date,
    double morningMilk = 0,
    double middayMilk = 0,
    double eveningMilk = 0,
    String? morningZeroReason,
    String? middayZeroReason,
    String? eveningZeroReason,
    int? scc,
    double? fatPct,
    double? proteinPct,
    double? lactosePct,
    String? parlourLane,
    double? milkingDurationMin,
  }) async {
    final body = {
      'cowId': cowId,
      'date': date,
      'morningMilk': morningMilk,
      'middayMilk': middayMilk,
      'eveningMilk': eveningMilk,
      if (morningZeroReason != null) 'morningZeroReason': morningZeroReason,
      if (middayZeroReason  != null) 'middayZeroReason':  middayZeroReason,
      if (eveningZeroReason  != null) 'eveningZeroReason': eveningZeroReason,
      if (scc != null) 'scc': scc,
      if (fatPct != null) 'fatPct': fatPct,
      if (proteinPct != null) 'proteinPct': proteinPct,
      if (lactosePct != null) 'lactosePct': lactosePct,
      if (parlourLane != null) 'parlourLane': parlourLane,
      if (milkingDurationMin != null) 'milkingDurationMin': milkingDurationMin,
    };
    // POST /api/milk returns {id, totalMilk, message} (no success wrapper)
    final r = await ApiClient.post('/milk', body);
    if (r is Map<String, dynamic>) return r;
    return {};
  }

  /// Returns sessions that were missing (not recorded + no reason) for a cow on a specific date.
  /// Result: { 'missing_sessions': ['morning', 'evening'], 'date': '...' }
  static Future<Map<String, dynamic>> getMissingSessions(String cowId, String date) async {
    try {
      final r = await ApiClient.get('/milk/missing-sessions?cowId=$cowId&date=$date');
      if (r is Map<String, dynamic>) return r;
      return {'missing_sessions': []};
    } catch (_) {
      return {'missing_sessions': []};
    }
  }

  // Herd summary — {today: {...}, trend: [...]}
  static Future<Map<String, dynamic>> getHerdSummary({int days = 30}) async {
    try {
      final r = await ApiClient.get('/milk/herd-summary?days=$days');
      if (r is Map<String, dynamic>) return r;
      return {'today': {}, 'trend': []};
    } catch (_) {
      return {'today': {}, 'trend': []};
    }
  }

  // Milk history for one cow — list of daily entries
  static Future<List<Map<String, dynamic>>> getCowMilkHistory(
      String cowId, {int days = 90}) async {
    try {
      final r = await ApiClient.get('/milk/cow/$cowId?days=$days');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  // Lactation curve — {actual: [...], curve: [...], calvingDate, lactationCount}
  static Future<Map<String, dynamic>> getLactationCurve(String cowId) async {
    try {
      final r = await ApiClient.get('/milk/lactation-curve/$cowId');
      if (r is Map<String, dynamic>) return r;
      return {};
    } catch (_) {
      return {};
    }
  }

  // Quality alerts — {alerts: [...], thresholds: {...}}
  /// [limit]/[offset]: server paging (limit 0 = count only, in `total`).
  /// Without [limit] the full list is returned, as before.
  static Future<Map<String, dynamic>> getQualityAlerts({int? limit, int offset = 0}) async {
    try {
      final q = limit == null ? '' : '?limit=$limit&offset=$offset';
      final r = await ApiClient.get('/milk/quality-alerts$q');
      if (r is Map<String, dynamic>) return r;
      return {'alerts': [], 'thresholds': {}};
    } catch (_) {
      return {'alerts': [], 'thresholds': {}};
    }
  }

  // Quality thresholds — always returns a Map with defaults
  static Future<Map<String, dynamic>> getThresholds() async {
    try {
      final r = await ApiClient.get('/milk/quality-thresholds');
      if (r is Map<String, dynamic>) return r;
      return _defaultThresholds();
    } catch (_) {
      return _defaultThresholds();
    }
  }

  static Map<String, dynamic> _defaultThresholds() => {
    'scc_warning': 200000,
    'scc_critical': 400000,
    'fat_min': 3.0,
    'fat_max': 5.5,
    'protein_min': 2.8,
    'protein_max': 4.5,
    'milk_price_per_liter': 35.0,
    'feed_cost_per_cow_day': 120.0,
  };

  static Future<bool> saveThresholds(Map<String, dynamic> body) async {
    try {
      final r = await ApiClient.put('/milk/quality-thresholds', body);
      return r != null;
    } catch (_) {
      return false;
    }
  }

  // Yield vs cost — {rows: [...], price_per_liter, feed_cost_per_cow_day, days}
  static Future<Map<String, dynamic>> getYieldVsCost({int days = 30}) async {
    try {
      final r = await ApiClient.get('/milk/yield-vs-cost?days=$days');
      if (r is Map<String, dynamic>) return r;
      return {'rows': [], 'price_per_liter': 35.0, 'feed_cost_per_cow_day': 120.0};
    } catch (_) {
      return {'rows': [], 'price_per_liter': 35.0, 'feed_cost_per_cow_day': 120.0};
    }
  }

  // Bulk tank entries
  static Future<List<Map<String, dynamic>>> getBulkTankEntries({int days = 30}) async {
    try {
      final r = await ApiClient.get('/bulk-tank?days=$days');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> addBulkTankEntry(Map<String, dynamic> body) async {
    try {
      final r = await ApiClient.post('/bulk-tank', body);
      return r != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteBulkTankEntry(String id) async {
    try {
      await ApiClient.delete('/bulk-tank/$id');
      return true;
    } catch (_) {
      return false;
    }
  }
}
