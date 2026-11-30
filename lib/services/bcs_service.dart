import 'auth/api_client.dart';

class BcsService {
  static Future<List<Map<String, dynamic>>> getBcsRecords({String? cowTag}) async {
    try {
      final q = (cowTag != null && cowTag.isNotEmpty) ? '?cow_tag=${Uri.encodeComponent(cowTag)}' : '';
      final r = await ApiClient.get('/bcs-records$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addBcsRecord(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/bcs-records', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteBcsRecord(String id) async {
    await ApiClient.delete('/bcs-records/$id');
  }

  static Future<Map<String, dynamic>> estimateBcs(String cowTag) async {
    final r = await ApiClient.get('/bcs/estimate?cow_tag=${Uri.encodeComponent(cowTag)}');
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<List<Map<String, dynamic>>> getBulkEstimates() async {
    try {
      final r = await ApiClient.get('/bcs/estimate-all');
      if (r is List) return r.cast<Map<String, dynamic>>();
      return [];
    } catch (_) { return []; }
  }

  static Future<List<Map<String, dynamic>>> getHerdBcs() async {
    try {
      final r = await ApiClient.get('/bcs/herd-bcs');
      if (r is List) return r.cast<Map<String, dynamic>>();
      return [];
    } catch (_) { return []; }
  }

  static String bcsCategory(double score) {
    if (score <= 2.0) return 'Thin';
    if (score <= 3.0) return 'Optimal';
    if (score <= 4.0) return 'Heavy';
    return 'Obese';
  }

  static String stageLabel(String? s) {
    switch (s) {
      case 'late_dry': return 'Late Dry';
      case 'early_lactation': return 'Early Lactation';
      case 'mid_lactation': return 'Mid Lactation';
      case 'late_lactation': return 'Late Lactation';
      case 'breeding': return 'Breeding';
      default: return 'General';
    }
  }
}
