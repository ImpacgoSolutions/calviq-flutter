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

  /// Active-withdrawal count and the number ending within 2 days, from the
  /// server's paged summary (one row downloaded instead of the whole list).
  /// Falls back to the list for servers without the summary.
  static Future<({int total, int urgent})> getWithdrawalStats() async {
    try {
      final body = await ApiClient.getRaw('/treatments/withdrawal-active?limit=1&include_total=true');
      if (body is Map) {
        final p = body['pagination'];
        final s = body['summary'];
        final total = p is Map ? p['total_records'] : null;
        final urgent = s is Map ? s['urgent'] : null;
        if (total is num && urgent is num) return (total: total.toInt(), urgent: urgent.toInt());
      }
    } catch (_) {}
    final list = await getWithdrawals();
    final urgent = list.where((w) {
      final end = DateTime.tryParse(w['withdrawal_ends_at']?.toString() ?? '');
      if (end == null) return false;
      final today = DateTime.now();
      return DateTime(end.year, end.month, end.day).difference(DateTime(today.year, today.month, today.day)).inDays <= 2;
    }).length;
    return (total: list.length, urgent: urgent);
  }

  /// Count of active withdrawals without downloading the list.
  static Future<int> getWithdrawalCount() async {
    final total = await _total('/treatments/withdrawal-active?limit=1&include_total=true');
    return total ?? (await getWithdrawals()).length;
  }

  /// Count of movements in the last [days] days without downloading them.
  static Future<int> getMovementCount({int days = 30}) async {
    final total = await _total('/compliance/movements?days=$days&limit=1&include_total=true');
    return total ?? (await getMovements(days: days)).length;
  }

  static Future<int?> _total(String endpoint) async {
    try {
      final body = await ApiClient.getRaw(endpoint);
      final p = body is Map ? body['pagination'] : null;
      final total = p is Map ? p['total_records'] : null;
      if (total is num) return total.toInt();
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>> addMovement(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/compliance/movements', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteMovement(String id) async {
    await ApiClient.delete('/compliance/movements/$id');
  }

  /// [preview]: only the first N rows of each record list (exact totals in
  /// `summary`); the complete data is exported through /exports instead.
  static Future<Map<String, dynamic>> getAuditExport({int days = 90, int? preview}) async {
    try {
      final r = await ApiClient.get('/compliance/audit-export?days=$days${preview != null ? '&preview=$preview' : ''}');
      return r is Map<String, dynamic> ? r : {};
    } catch (e) {
      throw Exception('Failed to fetch compliance data: $e');
    }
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
