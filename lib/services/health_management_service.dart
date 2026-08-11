// health_management_service.dart
import 'package:dfms/services/auth/api_client.dart';

class HealthManagementService {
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
