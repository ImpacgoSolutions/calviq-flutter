import '../services/auth/api_client.dart';

class VetVisitService {
  static Future<List<Map<String, dynamic>>> getVetVisits({int limit = 50}) async {
    try {
      final r = await ApiClient.get('/vet-visits?limit=$limit');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getVetVisit(String id) async {
    try {
      final r = await ApiClient.get('/vet-visits/$id');
      if (r is Map<String, dynamic>) return r;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> createVetVisit(Map<String, dynamic> body) async {
    try {
      final r = await ApiClient.post('/vet-visits', body);
      if (r is Map<String, dynamic>) return r;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> updateVetVisit(String id, Map<String, dynamic> body) async {
    try {
      final r = await ApiClient.put('/vet-visits/$id', body);
      return r != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> deleteVetVisit(String id) async {
    try {
      final r = await ApiClient.delete('/vet-visits/$id');
      if (r is Map) return r['success'] == true;
      return r != null;
    } catch (_) {
      return false;
    }
  }
}
