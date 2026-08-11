import '../services/auth/api_client.dart';

class CowReportService {
  static Future<List<dynamic>> getCowsByBlock(String blockId) async {
    final res = await ApiClient.get('/reports/cows/block/$blockId');
    if (res == null) return [];
    if (res is List) return res;
    if (res is Map) return res['data'] as List? ?? [];
    return [];
  }
}
