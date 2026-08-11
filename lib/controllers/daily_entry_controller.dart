import '../services/auth/api_client.dart';
import '../utils/constants.dart';

class DailyEntryController {
  static Future<List<dynamic>> getCows() async {
    final response = await ApiClient.get(ApiConstants.cows);
    if (response == null) return [];
    return response is List ? response : (response is Map ? (response['data'] as List? ?? []) : []);
  }

  static Future<List<dynamic>> getBlocks() async {
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      if (response == null) return [];
      return response is List ? response : (response is Map ? (response['data'] as List? ?? []) : []);
    } catch (_) {
      return [];
    }
  }

  static Future<List<dynamic>> getFeedItems() async {
    final response = await ApiClient.get(ApiConstants.inventory);
    if (response == null) return [];
    if (response is List) return response;
    if (response is Map) return response['items'] as List? ?? response['data'] as List? ?? [];
    return [];
  }

  static Future<void> saveMilkEntry(Map<String, dynamic> data) async {
    await ApiClient.post('/milk', data);
  }

  static Future<void> saveFeedEntry(Map<String, dynamic> data) async {
    await ApiClient.post('/feed', data);
  }
}
