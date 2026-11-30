import '../services/auth/api_client.dart';

class MilkReportService {

  /// FETCH MILK REPORT
  static Future<Map<String, dynamic>> fetchMilkReport(String filter) async {
    try {
      final r = await ApiClient.get('/reports/milk?filter=$filter');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) {
      return {};
    }
  }

  /// FETCH FARM SETTINGS
  static Future<String> fetchFarmName() async {
    try {
      final r = await ApiClient.get('/farm-settings');
      return r is Map ? r['farm_name']?.toString() ?? 'Farm Report' : 'Farm Report';
    } catch (_) {
      return 'Farm Report';
    }
  }
}