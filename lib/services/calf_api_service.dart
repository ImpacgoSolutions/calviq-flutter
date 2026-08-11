// lib/services/calf_api_service.dart
import '../models/block_model.dart';
import '../utils/constants.dart';
import '../services/auth/api_client.dart';

class CalfApiService {
  static Future<Map<String, dynamic>> getCalf(String calfId) async {
    try {
      print("🔍 Fetching calf with ID: $calfId");
      final response = await ApiClient.get("${ApiConstants.calves}/$calfId");
      print("📡 Raw response from /calves/$calfId: $response");

      if (response == null) {
        throw Exception('Response is null – check network or authorization');
      }

      // The backend returns a single object directly (no 'data' wrapper)
      Map<String, dynamic> calfData;
      if (response is Map<String, dynamic>) {
        // Direct row
        calfData = response;
      } else if (response is Map && response.containsKey('data')) {
        // Fallback in case backend changes
        calfData = response['data'] as Map<String, dynamic>;
      } else {
        throw Exception('Unexpected response format: ${response.runtimeType}');
      }

      // Validate essential fields
      if (calfData['id'] == null) {
        throw Exception('Calf ID missing in response');
      }

      print("✅ Parsed calf data: $calfData");
      return calfData;
    } catch (e) {
      print("❌ Error in getCalf: $e");
      // Re‑throw to be caught in the UI
      throw Exception("Failed to fetch calf: $e");
    }
  }

  static Future<List<Map<String, dynamic>>> getHealthRecords(
      String calfTag) async {
    try {
      final response = await ApiClient.get(
        "${ApiConstants.calfHealthRecords}?tag=$calfTag",
      );
      if (response == null) return [];

      List rawList = [];
      if (response is List) {
        rawList = response;
      } else if (response is Map && response.containsKey('data')) {
        rawList = response['data'] as List? ?? [];
      }
      return rawList.map((e) => e as Map<String, dynamic>).toList();
    } catch (e) {
      print('Error fetching calf health records: $e');
      return [];
    }
  }

  static Future<void> deleteCalf(String calfId) async {
    try {
      await ApiClient.delete("${ApiConstants.calves}/$calfId");
    } catch (e) {
      throw Exception("Failed to delete calf: $e");
    }
  }

  static Future<void> moveCalfToBlock(String calfId, String blockId) async {
    try {
      await ApiClient.put(
        "${ApiConstants.calves}/$calfId/move-block",
        {'block_id': blockId},
      );
    } catch (e) {
      throw Exception("Failed to move calf: $e");
    }
  }

  static Future<List<Block>> getBlocks() async {
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      if (response == null) return [];
      final List raw = response is List
          ? response
          : (response is Map ? (response['data'] as List? ?? []) : []);
      return raw.map((e) => Block(
        id: e['id']?.toString() ?? '',
        name: e['block_name']?.toString() ?? 'Unknown',
        animalCount: _toInt(e['animal_count']),
        capacity: _toInt(e['capacity']),
      )).toList();
    } catch (_) {
      return [];
    }
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    if (value is num) return value.toInt();
    return 0;
  }
}
