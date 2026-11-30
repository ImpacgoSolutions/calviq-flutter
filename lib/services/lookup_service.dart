import 'package:calviq/services/auth/api_client.dart';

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
      if (r is Map<String, dynamic>) return r; return null;
    } catch (_) {
      return null;
    }
  }

  // Generate payroll from attendance
  static Future<Map<String,dynamic>> generatePayroll(String payMonth) async {
    final r = await ApiClient.post('/staff/payroll/generate', {'pay_month': payMonth});
    return r is Map<String, dynamic> ? r : {};
  }

  /// Server-side tag search for the tag autocomplete: at most [limit] matches
  /// (tag number or breed), instead of downloading every tag. Offline, falls
  /// back to filtering the cached full tag list (previous behaviour).
  static Future<List<Map<String, dynamic>>> searchCowTags(String query, {int limit = 20}) async {
    final q = query.trim();
    try {
      final r = await ApiClient.getRaw(
          '/herd/tags?limit=$limit${q.isEmpty ? '' : '&search=${Uri.encodeQueryComponent(q)}'}');
      final data = r is Map ? r['data'] : r;
      return (data as List? ?? const [])
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } catch (_) {
      // Server search failed (usually offline): filter the in-memory or cached
      // tag list — no network download of every tag.
      final cached = _cowTagCache ?? await ApiClient.getCachedOnly('/herd/tags');
      final all = (cached is List ? cached : const [])
          .whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
      final lq = q.toLowerCase();
      return all
          .where((c) => lq.isEmpty ||
              (c['tag_number'] ?? '').toString().toLowerCase().contains(lq) ||
              (c['name'] ?? '').toString().toLowerCase().contains(lq))
          .take(limit)
          .toList();
    }
  }

  static void clearCache() {
    _cowTagCache = null;
    _staffCache = null;
    _cowCacheTime = null;
    _staffCacheTime = null;
  }
}
