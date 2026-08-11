import 'auth/api_client.dart';

class HeatDetectionService {
  static Future<List<Map<String, dynamic>>> getHeatEvents({String? cowTag, String? action}) async {
    try {
      final params = <String>[];
      if (cowTag != null && cowTag.isNotEmpty) params.add('cow_tag=${Uri.encodeComponent(cowTag)}');
      if (action != null && action != 'all') params.add('action=$action');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/heat-detection$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addHeatEvent(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/heat-detection', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteHeatEvent(String id) async {
    await ApiClient.delete('/heat-detection/$id');
  }

  static String intensityLabel(String? i) {
    switch (i) {
      case 'strong': return 'Strong';
      case 'mild': return 'Mild';
      default: return 'Moderate';
    }
  }

  static String actionLabel(String? a) {
    switch (a) {
      case 'inseminated': return 'Inseminated';
      case 'scheduled_ai': return 'AI Scheduled';
      default: return 'Observed Only';
    }
  }
}
