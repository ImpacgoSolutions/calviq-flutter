import '../services/auth/api_client.dart';

class DashboardApiService {
  static Future<Map<String, dynamic>> getDashboardSummary() async {
    return await ApiClient.get("/dashboard/summary");
  }

  static Future<List<dynamic>> getBlocksStats() async {
    return await ApiClient.get("/blocks/stats");
  }

  static Future<List<dynamic>> getInventory() async {
    return await ApiClient.get("/inventory");
  }

  static Future<Map<String, dynamic>> getFarmSettings() async {
    return await ApiClient.get("/farm-settings");
  }

  static Future<List<dynamic>> getNotifications() async {
    return await ApiClient.get("/notifications");
  }
}
