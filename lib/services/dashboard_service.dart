import 'package:calviq/models/inventory_item.dart';
import 'package:calviq/services/auth/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/dashboard_models.dart';

class DashboardService {
  static Future<String?> _getCurrentUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('logged_in_user_id');
    } catch (e) {
      return null;
    }
  }

  // ✅ Uses ApiClient (authenticated)
  static Future<Map<String, dynamic>> getTotalAnimals() async {
    try {
      final response = await ApiClient.get('/cows/count');

      return {
        'totalCows': response['totalCows'] ?? 0,
        'totalCalves': response['totalCalves'] ?? 0,
        'totalAnimals': response['totalAnimals'] ?? 0,
      };
    } catch (e) {
      throw Exception('Failed to load animal counts: $e');
    }
  }

  // ✅ Uses ApiClient (authenticated)
  static Future<double> getTodayMilk() async {
    try {
      final response = await ApiClient.get("/milk/today");
      if (response == null) return 0.0;
      return (response['totalMilk'] ?? 0).toDouble();
    } catch (_) {
      return 0.0;
    }
  }

  // ✅ Uses ApiClient (authenticated)
  // ✅ Uses ApiClient (authenticated)
  static Future<FarmSettings> getFarmSettings() async {
    try {
      final response = await ApiClient.get("/farm-settings");

      if (response == null) {
        return FarmSettings(farmName: "CFMS");
      }

      final settings = FarmSettings.fromJson(response);

      return settings;
    } catch (e) {
      // fallback (no crash)
      return FarmSettings(farmName: "CFMS");
    }
  }

  // ✅ Uses ApiClient (authenticated)
  static Future<DashboardSummary> getDashboardSummary() async {
    try {
      final response = await ApiClient.get("/dashboard/summary");
      if (response == null || response is! Map<String, dynamic>) {
        return DashboardSummary(totalCows: 0, totalMilk: 0);
      }
      return DashboardSummary.fromJson(response);
    } catch (_) {
      return DashboardSummary(totalCows: 0, totalMilk: 0);
    }
  }

  // ✅ Uses ApiClient (authenticated)
  static Future<List<BlockStats>> getBlocksStats() async {
    try {
      final r = await ApiClient.get("/blocks/stats");
      if (r is! List) return [];
      return r.whereType<Map<String, dynamic>>().map((e) => BlockStats.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  // ✅ Uses ApiClient (authenticated)
  /// [lowStockOnly]: only items below their minimum (server-side filter, same
  /// rule as the dashboard's low-stock alert) instead of the whole inventory.
  static Future<List<InventoryItem>> getInventory({bool lowStockOnly = false}) async {
    try {
      final r = await ApiClient.get(lowStockOnly ? "/inventory?low_stock=true" : "/inventory");
      if (r is! List) return [];
      return r.whereType<Map<String, dynamic>>().map((e) => InventoryItem.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  // ✅ Uses ApiClient for notifications (still needs user ID)
  static Future<List<NotificationData>> getNotifications() async {
    final userId = await _getCurrentUserId();
    if (userId == null || userId.isEmpty) {
      return [];
    }
    try {
      final response = await ApiClient.get("/notifications/$userId");
      List<dynamic> jsonList = response is List ? response : [];
      return jsonList.map((e) => NotificationData.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<List<NotificationData>> getNotificationsForUser(
      String userId) async {
    try {
      final response = await ApiClient.get("/notifications/$userId");
      List<dynamic> jsonList = response is List ? response : [];
      return jsonList.map((e) => NotificationData.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await ApiClient.put("/notifications/read/$notificationId", {});
    } catch (e) {
      debugPrint('Notification error: $e');
      rethrow;
    }
  }

  static Future<void> clearAllNotifications() async {
    final userId = await _getCurrentUserId();
    if (userId == null) return;
    try {
      await ApiClient.delete("/notifications/clear/$userId");
    } catch (e) {
      debugPrint('Notification error: $e');
      rethrow;
    }
  }

  static Future<List<Cow>> getAnimalsInBlock(String blockId) async {
    try {
      final r = await ApiClient.get("/blocks/$blockId/animals");
      if (r is! List) return [];
      return r.whereType<Map<String, dynamic>>().map((e) => Cow.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }
}
