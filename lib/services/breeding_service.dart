import 'auth/api_client.dart';

class BreedingService {
  static Future<List<Map<String, dynamic>>> getBulls() async {
    try {
      final r = await ApiClient.get('/bulls');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addBull(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/bulls', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateBull(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/bulls/$id', data);
  }

  static Future<void> deleteBull(String id) async {
    await ApiClient.delete('/bulls/$id');
  }

  static Future<List<Map<String, dynamic>>> getSemen() async {
    try {
      final r = await ApiClient.get('/semen');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addSemen(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/semen', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateSemen(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/semen/$id', data);
  }

  static Future<void> deleteSemen(String id) async {
    await ApiClient.delete('/semen/$id');
  }

  static Future<List<Map<String, dynamic>>> getInseminations({String? outcome, String? cowTag}) async {
    try {
      final params = <String, String>{};
      if (outcome != null) params['outcome'] = outcome;
      if (cowTag != null) params['cow_tag'] = cowTag;
      final query = params.isEmpty ? '' : '?' + params.entries.map((e) => '${e.key}=${e.value}').join('&');
      final r = await ApiClient.get('/insemination$query');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addInsemination(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/insemination', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateInsemination(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/insemination/$id', data);
  }

  static Future<void> deleteInsemination(String id) async {
    await ApiClient.delete('/insemination/$id');
  }

  static String inseminationOutcomeLabel(String? o) {
    switch (o) {
      case 'confirmed_pregnant': return 'Confirmed Pregnant';
      case 'not_pregnant': return 'Not Pregnant';
      default: return 'Pending';
    }
  }

  static String inseminationMethodLabel(String? m) {
    return m == 'natural' ? 'Natural Service' : 'Artificial Insemination';
  }
}
