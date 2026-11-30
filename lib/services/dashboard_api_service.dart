import '../services/auth/api_client.dart';

class DashboardApiService {
  static Future<Map<String, dynamic>> getDashboardSummary() async {
    try {
      final r = await ApiClient.get('/dashboard/summary');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) {
      return {};
    }
  }

  static Future<List<dynamic>> getBlocksStats() async {
    try {
      final r = await ApiClient.get('/blocks/stats');
      return r is List ? r : [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<dynamic>> getInventory() async {
    try {
      final r = await ApiClient.get('/inventory');
      return r is List ? r : [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getFarmSettings() async {
    try {
      final r = await ApiClient.get('/farm-settings');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) {
      return {};
    }
  }

  static Future<List<dynamic>> getNotifications() async {
    try {
      final r = await ApiClient.get('/notifications');
      return r is List ? r : [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getTotalAnimals() async {
    try {
      final r = await ApiClient.get('/dashboard/summary');
      if (r is! Map<String, dynamic>) {
        return {'totalCows': 0, 'totalCalves': 0, 'totalAnimals': 0};
      }
      return {
        'totalCows': r['totalCows'] ?? 0,
        'totalCalves': r['totalCalves'] ?? 0,
        'totalAnimals': r['totalAnimals'] ?? 0,
      };
    } catch (_) {
      return {'totalCows': 0, 'totalCalves': 0, 'totalAnimals': 0};
    }
  }
}
