import 'auth/api_client.dart';

class HerdService {
  static Future<List<Map<String, dynamic>>> getDryCows() async {
    try {
      final r = await ApiClient.get('/herd/dry-cows');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addDryCow(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/herd/dry-cows', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> markCalved(String id, String calvingDate) async {
    await ApiClient.patch('/herd/dry-cows/$id/calved', {'actual_calving_date': calvingDate});
  }

  static Future<void> deleteDryCow(String id) async {
    await ApiClient.delete('/herd/dry-cows/$id');
  }

  static Future<Map<String, dynamic>> estimateDryCow(String cowTag) async {
    final r = await ApiClient.get('/herd/dry-cows/estimate?cow_tag=${Uri.encodeComponent(cowTag)}');
    return r is Map<String, dynamic> ? r : {};
  }
}
