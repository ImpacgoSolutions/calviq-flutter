import 'package:calviq/services/auth/api_client.dart';

class PayrollService {
  static Future<List<Map<String, dynamic>>> getPayroll({String? month}) async {
    try {
      final q = month != null ? '?month=$month' : '';
      final r = await ApiClient.get('/staff/payroll$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
