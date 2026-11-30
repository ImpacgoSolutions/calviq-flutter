import '../utils/constants.dart';
import 'auth/api_client.dart';

class DailyEntryController {

  static Future<List<dynamic>> getCows() async {
    try {
      final r = await ApiClient.get(ApiConstants.cows);
      return r is List ? r : [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<dynamic>> getBlocks() async {
    try {
      final r = await ApiClient.get(ApiConstants.blocks);
      if (r is List) return r;
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<dynamic>> getFeedItems() async {
    try {
      final r = await ApiClient.get(ApiConstants.inventory);
      return r is List ? r : [];
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveMilkEntry(Map<String, dynamic> data) async {
    await ApiClient.post('/milk', data);
  }

  static Future<void> saveFeedEntry(Map<String, dynamic> data) async {
    await ApiClient.post('/feed', data);
  }
}
