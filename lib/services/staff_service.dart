import '../models/staff_member.dart';
import 'auth/api_client.dart';

class StaffService {

  static Future<List<StaffMember>> fetchStaff() async {
    try {
      final r = await ApiClient.get('/staff');
      final List data = r is List ? r : [];
      return data.map((e) => StaffMember.fromJson(e)).toList();
    } catch (_) {
      throw Exception("Failed to load staff");
    }
  }
}
