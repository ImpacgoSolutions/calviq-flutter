import 'package:dfms/services/auth/api_client.dart';

class LookupService {
  // In-memory cache (cleared when app restarts)
  static List<Map<String,dynamic>>? _cowTagCache;
  static List<Map<String,dynamic>>? _staffCache;
  static DateTime? _cowCacheTime;
  static DateTime? _staffCacheTime;
  static const _cacheDuration = Duration(minutes: 5);

  // Returns list of {id, tag_number, name, status, breed}
  static Future<List<Map<String,dynamic>>> getCowTags({bool forceRefresh = false}) async {
    if (!forceRefresh && _cowTagCache != null && _cowCacheTime != null &&
        DateTime.now().difference(_cowCacheTime!) < _cacheDuration) {
      return _cowTagCache!;
    }
    try {
      final r = await ApiClient.get('/herd/tags');
      _cowTagCache = (r as List? ?? []).cast<Map<String,dynamic>>();
      _cowCacheTime = DateTime.now();
      return _cowTagCache!;
    } catch (_) {
      return _cowTagCache ?? [];
    }
  }

  // Returns list of {id, name, role}
  static Future<List<Map<String,dynamic>>> getStaffList({bool forceRefresh = false}) async {
    if (!forceRefresh && _staffCache != null && _staffCacheTime != null &&
        DateTime.now().difference(_staffCacheTime!) < _cacheDuration) {
      return _staffCache!;
    }
    try {
      final r = await ApiClient.get('/staff/simple');
      _staffCache = (r as List? ?? []).cast<Map<String,dynamic>>();
      _staffCacheTime = DateTime.now();
      return _staffCache!;
    } catch (_) {
      return _staffCache ?? [];
    }
  }

  // Returns last insemination record for a cow tag, or null
  static Future<Map<String,dynamic>?> getLastInseminationForCow(String cowTag) async {
    try {
      final r = await ApiClient.get('/insemination/last-for-cow?cow_tag=${Uri.encodeComponent(cowTag)}');
      if (r == null) return null;
      return r as Map<String,dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Generate payroll from attendance
  static Future<Map<String,dynamic>> generatePayroll(String payMonth) async {
    final r = await ApiClient.post('/staff/payroll/generate', {'pay_month': payMonth});
    return r as Map<String,dynamic>;
  }

  static void clearCache() {
    _cowTagCache = null;
    _staffCache = null;
    _cowCacheTime = null;
    _staffCacheTime = null;
  }
}
