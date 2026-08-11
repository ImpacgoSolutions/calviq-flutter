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
