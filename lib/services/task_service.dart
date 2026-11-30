import 'auth/api_client.dart';

class TaskService {
  static Future<List<Map<String, dynamic>>> getTasks({
    String? status,
    String? category,
  }) async {
    try {
      final params = <String>[];
      if (status != null && status != 'all') params.add('status=$status');
      if (category != null && category != 'all') params.add('category=$category');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/tasks$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  /// Tasks whose due_date is in [from]..[to] (inclusive), all pages.
  /// Falls back to the full legacy list if the paged call fails.
  static Future<List<Map<String, dynamic>>> getTasksDueBetween(
      DateTime from, DateTime to) async {
    try {
      return await _allPages(
          '/tasks?start_date=${_ymd(from)}&end_date=${_ymd(to)}');
    } catch (_) {
      // Paged call failed: use the cached full list (offline behaviour as
      // before) filtered to the range — never re-download every task.
      final f = _ymd(from), t = _ymd(to);
      return (await _cachedList('/tasks')).where((x) {
        final d = (x['due_date'] ?? '').toString();
        return d.length >= 10 && d.substring(0, 10).compareTo(f) >= 0 && d.substring(0, 10).compareTo(t) <= 0;
      }).toList();
    }
  }

  static Future<List<Map<String, dynamic>>> _cachedList(String endpoint) async {
    final r = await ApiClient.getCachedOnly(endpoint);
    final list = r is List ? r : (r is Map && r['data'] is List ? r['data'] as List : const []);
    return list.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
  }

  /// Number of open tasks due today (`/tasks/today`) without downloading them.
  static Future<int> getTodayTaskCount() =>
      _count('/tasks/today', () => _cachedList('/tasks/today'));

  /// Number of overdue open tasks (`/tasks/overdue`) without downloading them.
  static Future<int> getOverdueTaskCount() =>
      _count('/tasks/overdue', () => _cachedList('/tasks/overdue'));

  static Future<int> _count(String endpoint,
      Future<List<Map<String, dynamic>>> Function() legacy) async {
    try {
      final body = await ApiClient.getRaw('$endpoint?limit=1&include_total=true');
      final p = body is Map ? body['pagination'] : null;
      final total = p is Map ? p['total_records'] : null;
      if (total is num) return total.toInt();
      if (body is Map && body['data'] is List) return (body['data'] as List).length;
    } catch (_) {}
    return (await legacy()).length;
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

  static Future<List<Map<String, dynamic>>> getTodayTasks() async {
    try {
      final r = await ApiClient.get('/tasks/today');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<List<Map<String, dynamic>>> getOverdueTasks() async {
    try {
      final r = await ApiClient.get('/tasks/overdue');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) { return []; }
  }

  static Future<void> createTask(Map<String, dynamic> data) async {
    await ApiClient.post('/tasks', data);
  }

  static Future<void> updateTask(String id, Map<String, dynamic> data) async {
    await ApiClient.put('/tasks/$id', data);
  }

  static Future<void> completeTask(String id, {String? completedByName}) async {
    await ApiClient.patch(
      '/tasks/$id/complete',
      {'completed_by_name': completedByName},
    );
  }

  static Future<void> deleteTask(String id) async {
    await ApiClient.delete('/tasks/$id');
  }

  static String priorityLabel(String? p) {
    switch (p) {
      case 'high': return 'High';
      case 'medium': return 'Medium';
      case 'low': return 'Low';
      default: return 'Medium';
    }
  }

  static String categoryLabel(String? c) {
    switch (c) {
      case 'feeding': return 'Feeding';
      case 'health': return 'Health';
      case 'milking': return 'Milking';
      case 'maintenance': return 'Maintenance';
      case 'reproduction': return 'Reproduction';
      case 'general': return 'General';
      default: return c != null && c.isNotEmpty
          ? c[0].toUpperCase() + c.substring(1)
          : 'General';
    }
  }

  static String statusLabel(String? s) {
    switch (s) {
      case 'pending': return 'Pending';
      case 'in_progress': return 'In Progress';
      case 'completed': return 'Completed';
      default: return 'Pending';
    }
  }
}
