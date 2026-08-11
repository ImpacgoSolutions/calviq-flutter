import 'auth/api_client.dart';

class ComplianceService {
  static Future<List<Map<String, dynamic>>> getWithdrawals() async {
    try {
      final r = await ApiClient.get('/treatments/withdrawal-active');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<List<Map<String, dynamic>>> getMovements({
    int? days,
    String? animalTag,
    String? movementType,
  }) async {
    try {
      final params = <String>[];
      if (days != null) params.add('days=$days');
      if (animalTag != null && animalTag.isNotEmpty) {
        params.add('animal_tag=${Uri.encodeComponent(animalTag)}');
      }
      if (movementType != null && movementType != 'all') {
        params.add('movement_type=$movementType');
      }
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/compliance/movements$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<Map<String, dynamic>> addMovement(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/compliance/movements', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteMovement(String id) async {
    await ApiClient.delete('/compliance/movements/$id');
  }

  static Future<Map<String, dynamic>> getAuditExport({int days = 90}) async {
    try {
      final r = await ApiClient.get('/compliance/audit-export?days=$days');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  static String movementTypeLabel(String? type) {
    switch (type) {
      case 'purchase': return 'Purchase';
      case 'sale': return 'Sale';
      case 'transfer': return 'Transfer';
      case 'death': return 'Death';
      case 'birth': return 'Birth';
      case 'loan_in': return 'Loan In';
      case 'loan_out': return 'Loan Out';
      default: return type != null && type.isNotEmpty
          ? type[0].toUpperCase() + type.substring(1)
          : 'Unknown';
    }
  }
}
