// lib/services/vaccination_api_service.dart
import '../services/auth/api_client.dart';
import '../utils/constants.dart';

class VaccinationApiService {
  /// CREATE VACCINATION
  static Future<Map<String, dynamic>> createVaccination(
      Map<String, dynamic> vaccinationData) async {
    try {
      final response = await ApiClient.post(
        ApiConstants.vaccinations,
        vaccinationData,
      );
      return response is Map<String, dynamic> ? response : {};
    } catch (e) {
      print("❌ Vaccination API error: $e");
      rethrow;
    }
  }

  /// GET ALL VACCINATIONS
  static Future<List<Map<String, dynamic>>> getAllVaccinations() async {
    try {
      final response = await ApiClient.get(ApiConstants.vaccinations);
      if (response is List) return List<Map<String, dynamic>>.from(response);
      return [];
    } catch (e) {
      print("❌ Error fetching vaccinations: $e");
      rethrow;
    }
  }
}