// health_management_service.dart
import 'package:calviq/services/auth/api_client.dart';

/// What the Health hub shows: newest activities, soonest tasks, exact counts.
class HealthHubSnapshot {
  HealthHubSnapshot({
    required this.treatments,
    required this.vaccinations,
    required this.activeIssues,
    required this.treatmentTotal,
    required this.activeIssueCount,
  });
  final List<Map<String, dynamic>> treatments;
  final List<Map<String, dynamic>> vaccinations;
  final List<Map<String, dynamic>> activeIssues;
  final int treatmentTotal;
  final int activeIssueCount;
}

class HealthManagementService {
  /// Health hub data in a few small paged requests (server-sorted, a handful
  /// of rows each) instead of downloading every treatment, vaccination and
  /// issue to show 5 activities, 2 tasks and two counts:
  ///  • 5 newest treatments (+ exact total)      • 2 soonest follow-ups
  ///  • 5 newest administered vaccinations        • 2 soonest scheduled ones
  ///  • 2 oldest open issues (+ exact open count from the server summary)
  /// The top-N of these unions equals the top-N of the full lists.
  static Future<HealthHubSnapshot> fetchHubSnapshot() async {
    Future<Map<String, dynamic>?> raw(String url) async {
      try {
        final r = await ApiClient.getRaw(url);
        return r is Map<String, dynamic> ? r : null;
      } catch (_) {
        return null; // same as before: a failed part shows as empty
      }
    }

    List<Map<String, dynamic>> rows(Map<String, dynamic>? r) => r?['data'] is List
        ? (r!['data'] as List).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
        : <Map<String, dynamic>>[];

    List<Map<String, dynamic>> union(List<Map<String, dynamic>> a, List<Map<String, dynamic>> b) {
      final seen = <String>{};
      return [...a, ...b].where((r) => seen.add(r['id']?.toString() ?? '${seen.length}')).toList();
    }

    final res = await Future.wait([
      raw('/treatments?limit=5&include_total=true'),
      raw('/treatments?limit=2&requires_followup=true&sort_by=next_treatment_date&sort_order=asc'),
      raw('/vaccinations?limit=5&status=Administered&sort_by=administered_date'),
      raw('/vaccinations?limit=2&status=Scheduled&sort_by=scheduled_date&sort_order=asc'),
      raw('/healthissue?limit=2&status=active&sort_by=created_at&sort_order=asc'),
    ]);
    final recentTreatments = rows(res[0]);
    final issues = rows(res[4]);
    final total = (res[0]?['pagination'] is Map ? (res[0]!['pagination'] as Map)['total_records'] : null) as num?;
    final open = (res[4]?['summary'] is Map ? (res[4]!['summary'] as Map)['active_count'] : null) as num?;
    return HealthHubSnapshot(
      treatments: union(recentTreatments, rows(res[1])),
      vaccinations: union(rows(res[2]), rows(res[3])),
      activeIssues: issues,
      treatmentTotal: total?.toInt() ?? recentTreatments.length,
      activeIssueCount: open?.toInt() ?? issues.length,
    );
  }

  // ------------------- Treatments -------------------
  static Future<List<Map<String, dynamic>>> fetchTreatments() async {
    try {
      final r = await ApiClient.get('/treatments');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  // ------------------- Vaccinations -------------------
  static Future<List<Map<String, dynamic>>> fetchVaccinations() async {
    try {
      final r = await ApiClient.get('/vaccinations');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> fetchVaccinationById(String id) async {
    try {
      final r = await ApiClient.get('/vaccinations/$id');
      if (r is Map<String, dynamic>) return r;
      throw Exception('Unexpected response format');
    } catch (e) {
      throw Exception('Failed to load vaccination details: $e');
    }
  }

  static Future<Map<String, dynamic>> fetchIssueDetail(String issueId) async {
    try {
      final r = await ApiClient.get('/healthissue/$issueId');
      if (r is Map<String, dynamic>) return r;
      throw Exception('Unexpected response format');
    } catch (e) {
      throw Exception('Failed to load issue details: $e');
    }
  }

  // ------------------- Issues -------------------
  static Future<List<Map<String, dynamic>>> fetchIssues() async {
    try {
      final r = await ApiClient.get('/healthissue');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  // ------------------- Mark vaccination as completed -------------------
  static Future<void> markVaccinationComplete(String id) async {
    try {
      final body = {
        'status': 'Administered',
        'administeredDate': DateTime.now().toIso8601String().split('T')[0],
      };
      await ApiClient.patch('/vaccinations/$id/status', body);
    } catch (e) {
      throw Exception('Failed to mark vaccination complete');
    }
  }

  // ------------------- Mark treatment follow-up as completed -------------------
  static Future<void> markTreatmentFollowUpComplete(String id) async {
    try {
      await ApiClient.patch('/treatments/$id', {'requiresFollowup': false});
    } catch (e) {
      throw Exception('Failed to mark treatment follow-up complete');
    }
  }

  // ------------------- Resolve issue -------------------
  static Future<void> resolveIssue(String id) async {
    try {
      await ApiClient.patch('/healthissue/$id/resolve', {});
    } catch (e) {
      throw Exception('Failed to resolve issue');
    }
  }
}
