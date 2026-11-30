import 'auth/api_client.dart';

class CalvingService {
  static Future<List<Map<String, dynamic>>> getCalvings({String? cowTag}) async {
    try {
      final q = (cowTag != null && cowTag.isNotEmpty) ? '?cow_tag=${Uri.encodeComponent(cowTag)}' : '';
      final r = await ApiClient.get('/calving-records$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  /// Calving records with calving_date in [from]..[to] (inclusive), all pages.
  /// Falls back to the full legacy list if the paged call fails.
  static Future<List<Map<String, dynamic>>> getCalvingsBetween(
      DateTime from, DateTime to) async {
    try {
      return await _allPages(
          '/calving-records?start_date=${_ymd(from)}&end_date=${_ymd(to)}');
    } catch (_) {
      // Paged call failed: cached full list (offline behaviour as before),
      // filtered to the range — never re-download every calving record.
      final r = await ApiClient.getCachedOnly('/calving-records');
      final list = r is List ? r : (r is Map && r['data'] is List ? r['data'] as List : const []);
      final f = _ymd(from), t = _ymd(to);
      return list.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).where((x) {
        final d = (x['calving_date'] ?? '').toString();
        return d.length >= 10 && d.substring(0, 10).compareTo(f) >= 0 && d.substring(0, 10).compareTo(t) <= 0;
      }).toList();
    }
  }

  /// Loads every page of a paginated list [endpoint] (limit=200, following
  /// next_cursor until has_more=false). Throws if the server does not answer
  /// with the paginated envelope, so callers can fall back to the legacy call.
  static Future<List<Map<String, dynamic>>> _allPages(String endpoint) async {
    final out = <Map<String, dynamic>>[];
    String? cursor;
    for (var page = 0; page < 50; page++) {
      final c = cursor == null ? '' : '&cursor=${Uri.encodeComponent(cursor)}';
      final body = await ApiClient.getRaw('$endpoint&limit=200$c');
      if (body is! Map || body['data'] is! List) {
        throw StateError('unexpected response for $endpoint');
      }
      out.addAll((body['data'] as List).whereType<Map<String, dynamic>>());
      final p = body['pagination'];
      if (p is! Map) break; // server ignored paging → it already sent everything
      cursor = p['has_more'] == true ? p['next_cursor']?.toString() : null;
      if (cursor == null || cursor.isEmpty) break;
    }
    return out;
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<Map<String, dynamic>> addCalving(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/calving-records', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteCalving(String id) async {
    await ApiClient.delete('/calving-records/$id');
  }

  static String easelabel(String? e) {
    switch (e) {
      case 'assisted': return 'Assisted';
      case 'difficult': return 'Difficult';
      case 'caesarean': return 'Caesarean';
      default: return 'Normal';
    }
  }
}
