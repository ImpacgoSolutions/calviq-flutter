import '../services/auth/api_client.dart';

class FeedNutritionService {
  // ── TMR RATION BUILDER ────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getRations() async {
    try {
      final r = await ApiClient.get('/rations');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getRation(String id) async {
    final r = await ApiClient.get('/rations/$id');
    if (r is Map<String, dynamic>) return r;
    return {};
  }

  static Future<Map<String, dynamic>> createRation(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/rations', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateRation(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/rations/$id', data);
  }

  static Future<void> deleteRation(String id) async {
    await ApiClient.delete('/rations/$id');
  }

  static Future<Map<String, dynamic>> addIngredient(
      String recipeId, Map<String, dynamic> data) async {
    final r = await ApiClient.post('/rations/$recipeId/ingredients', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateIngredient(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/ration-ingredients/$id', data);
  }

  static Future<void> deleteIngredient(String id) async {
    await ApiClient.delete('/ration-ingredients/$id');
  }

  // ── PASTURE MANAGEMENT ────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getPastureCovers({int days = 90}) async {
    try {
      final r = await ApiClient.get('/pasture-covers?days=$days');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getPastureSummary() async {
    try {
      final r = await ApiClient.get('/pasture-covers/summary');
      if (r is Map<String, dynamic>) return r;
      return {};
    } catch (_) {
      return {};
    }
  }

  static Future<Map<String, dynamic>> addPastureCover(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/pasture-covers', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deletePastureCover(String id) async {
    await ApiClient.delete('/pasture-covers/$id');
  }

  // ── FEED INVENTORY ────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getFeedInventory() async {
    try {
      final r = await ApiClient.get('/feed/inventory');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  // ── FEED COST PER LITRE ───────────────────────────────────────────────

  static Future<Map<String, dynamic>> getFeedCostPerLitre({int days = 30}) async {
    try {
      final r = await ApiClient.get('/feed/cost-per-litre?days=$days');
      if (r is Map<String, dynamic>) return r;
      return {};
    } catch (_) {
      return {};
    }
  }

  // ── FORAGES & SUPPLEMENT LOG ──────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getSupplementLogs({
    int days = 30,
    String? type,
  }) async {
    try {
      final q = type != null ? '?days=$days&type=$type' : '?days=$days';
      final r = await ApiClient.get('/supplement-logs$q');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addSupplementLog(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/supplement-logs', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteSupplementLog(String id) async {
    await ApiClient.delete('/supplement-logs/$id');
  }

  // ── NUTRITIONIST COLLABORATION ────────────────────────────────────────

  static Future<Map<String, dynamic>> getNutritionistSummary() async {
    try {
      final r = await ApiClient.get('/nutritionist/summary');
      if (r is Map<String, dynamic>) return r;
      return {};
    } catch (_) {
      return {};
    }
  }
}
