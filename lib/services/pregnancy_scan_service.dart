import 'auth/api_client.dart';

class PregnancyScanService {
  static Future<List<Map<String, dynamic>>> getScans({String? cowTag, String? result}) async {
    try {
      final params = <String>[];
      if (cowTag != null && cowTag.isNotEmpty) params.add('cow_tag=${Uri.encodeComponent(cowTag)}');
      if (result != null && result != 'all') params.add('result=$result');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/pregnancy-scans$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addScan(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/pregnancy-scans', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteScan(String id) async {
    await ApiClient.delete('/pregnancy-scans/$id');
  }

  static String resultLabel(String? r) {
    switch (r) {
      case 'pregnant':
        return 'Pregnant';
      case 'open':
        return 'Open (Not Pregnant)';
      case 'repeat':
        return 'Repeat Breeding';
      case 'uncertain':
        return 'Uncertain';
      default:
        return 'Pregnant';
    }
  }

  static String methodLabel(String? m) {
    switch (m) {
      case 'ultrasound':
        return 'Ultrasound';
      case 'blood_test':
        return 'Blood Test';
      default:
        return 'Rectal Palpation';
    }
  }
}
