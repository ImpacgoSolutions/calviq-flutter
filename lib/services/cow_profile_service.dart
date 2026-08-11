import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../services/auth/api_client.dart';

class CowProfileService {
  /// GET SINGLE COW
  static Future<Map<String, dynamic>> getCow(String cowId) async {
    try {
      return await ApiClient.get("${ApiConstants.cows}/$cowId");
    } catch (e) {
      throw Exception("Failed to load cow: $e");
    }
  }

  
  static Future<List<Map<String, dynamic>>> getBlocks() async {
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      if (response == null) return [];
      final List raw = response is List
          ? response
          : (response is Map ? (response['data'] as List? ?? []) : []);
      return raw.map((b) => <String, dynamic>{
        'id': b['id']?.toString() ?? '',
        'block_name': b['block_name']?.toString() ?? 'Unknown',
        'block_type': b['block_type']?.toString() ?? 'General',
        'capacity': b['capacity'] ?? 0,
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// GET MILK RECORDS
  static Future<List<Map<String, dynamic>>> getMilkRecords(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.cows}/$cowId/milk");
      if (response is List) return response.cast<Map<String, dynamic>>();
      if (response is Map && response['data'] != null) {
        return (response['data'] as List).cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      throw Exception("Failed to fetch milk records: $e");
    }
  }

  /// GET HEALTH RECORDS (treatments by cow tag)
  static Future<List<Map<String, dynamic>>> getHealthRecords(String tag) async {
    try {
      final response =
          await ApiClient.get("${ApiConstants.treatments}/cow/$tag");
      if (response is Map &&
          response['data'] != null &&
          response['data'] is List) {
        return (response['data'] as List).cast<Map<String, dynamic>>();
      }
      if (response is List) {
        return response.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      print("Health fetch error: $e");
      return [];
    }
  }

  /// GET FEED RECORDS
  static Future<List<Map<String, dynamic>>> getFeedRecords(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.cows}/$cowId/feed");
      if (response is List) {
        return response.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      debugPrint("Feed fetch error: $e");
      return [];
    }
  }

  /// GET VACCINATIONS FOR A COW (by cow_id)
  static Future<List<Map<String, dynamic>>> getVaccinations(String cowId) async {
    try {
      final response = await ApiClient.get("${ApiConstants.vaccinations}?cow_id=$cowId");
      List<dynamic> records = [];
      if (response is List) {
        records = response;
      } else if (response is Map && response['data'] != null) {
        records = response['data'] as List;
      }
      return records.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint("Vaccinations fetch error: $e");
      return [];
    }
  }

  /// GET OPERATION NOTES FOR A COW (movement log)
  static Future<List<Map<String, dynamic>>> getOperationNotes(String cowId) async {
    try {
      final response = await ApiClient.get("/operation-notes/cow/$cowId");
      List<dynamic> records = [];
      if (response is List) {
        records = response;
      } else if (response is Map && response['data'] != null) {
        records = response['data'] as List;
      }
      return records.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint("Operation notes fetch error: $e");
      return [];
    }
  }

}
