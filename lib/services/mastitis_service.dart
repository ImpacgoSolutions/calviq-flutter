import 'auth/api_client.dart';

class MastitisService {
  static Future<List<Map<String, dynamic>>> getMastitisRecords({String? status, String? cowTag}) async {
    try {
      final params = <String>[];
      if (status != null && status != 'all') params.add('status=$status');
      if (cowTag != null && cowTag.isNotEmpty) params.add('cow_tag=${Uri.encodeComponent(cowTag)}');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/mastitis$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addMastitisRecord(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/mastitis', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> markResolved(String id, String resolvedDate) async {
    await ApiClient.patch('/mastitis/$id/resolve', {'resolved_date': resolvedDate});
  }

  static Future<void> deleteMastitisRecord(String id) async {
    await ApiClient.delete('/mastitis/$id');
  }

  static Future<Map<String, dynamic>> estimateMastitis(String cowTag) async {
    final r = await ApiClient.get('/mastitis/estimate?cow_tag=${Uri.encodeComponent(cowTag)}');
    return r is Map<String, dynamic> ? r : {};
  }

  static String severityLabel(String? s) {
    switch (s) {
      case 'subclinical': return 'Subclinical';
      case 'moderate': return 'Moderate';
      case 'severe': return 'Severe';
      default: return 'Mild';
    }
  }

  static String detectionLabel(String? d) {
    switch (d) {
      case 'CMT': return 'CMT Test';
      case 'SCC': return 'SCC High';
      case 'clinical_signs': return 'Clinical Signs';
      default: return 'Visual';
    }
  }
}
