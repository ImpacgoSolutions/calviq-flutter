import '../models/staff_member.dart';
import '../utils/constants.dart';
import '../services/auth/api_client.dart';

class StaffController {
  static Future<List<StaffMember>> getStaffMembers() async {
    try {
      final r = await ApiClient.get(ApiConstants.staff);
      final List<dynamic> data = r is List ? r : (r is Map ? (r['data'] as List? ?? []) : []);
      return data.map((json) => StaffMember.fromJson(json)).toList();
    } catch (e) {
      throw Exception("Failed to load staff: $e");
    }
  }

  static Future<StaffMember> createStaff({
    required String email,
    required String username,
    required String password,
    required String role,
  }) async {
    try {
      final r = await ApiClient.post(ApiConstants.staff, {
        'email': email,
        'username': username,
        'password': password,
        'role': role,
      });
      if (r is Map && r['queued'] == true) {
        throw Exception('Staff creation queued for sync — check when back online');
      }
      final data = r is Map ? (r['data'] ?? r) : r;
      if (data is Map<String, dynamic>) {
        return StaffMember.fromJson(data);
      }
      throw Exception("Unexpected response format");
    } catch (e) {
      rethrow;
    }
  }
}
