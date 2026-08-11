import 'auth/api_client.dart';

class CalvingService {
  static Future<List<Map<String, dynamic>>> getCalvings({String? cowTag}) async {
    try {
      final q = (cowTag != null && cowTag.isNotEmpty) ? '?cow_tag=${Uri.encodeComponent(cowTag)}' : '';
      final r = await ApiClient.get('/calving-records$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addCalving(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/calving-records', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteCalving(String id) async {
    await ApiClient.delete('/calving-records/$id');
  }

  static String easelabel(String? e) {
    switch (e) {
      case 'assisted': return 'Assisted';
      case 'difficult': return 'Difficult';
      case 'caesarean': return 'Caesarean';
      default: return 'Normal';
    }
  }
}
