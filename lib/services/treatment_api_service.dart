//lib/services/treatment_api_service.dart
import 'package:flutter/material.dart';

import '../services/auth/api_client.dart';
import '../utils/constants.dart';

class TreatmentApiService {

  static Future<List<Map<String, dynamic>>> getAllCows() async {
    try {
      final r = await ApiClient.get(ApiConstants.cows);
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> submitTreatment(
      Map<String, dynamic> treatmentData) async {
    try {
      final Map<String, dynamic> apiPayload = {
        'cowTag': treatmentData['cow_tag'] ?? '',
        'treatmentType': treatmentData['treatment_type'] ?? '',
        'medicationName': treatmentData['medication_name'] ?? '',
        'diagnosis': treatmentData['diagnosis'] ?? '',
        'dosage': treatmentData['dosage'] ?? '',
        'route': treatmentData['administration_route'] ?? '',
        'frequency': treatmentData['frequency'] ?? '',
        'duration': treatmentData['duration'] ?? '',
        'treatmentDate': treatmentData['treatment_date'] ?? '',
        'treatmentTime': treatmentData['treatment_time'] ?? '',
        'requiresFollowup': treatmentData['requires_followup'] ?? false,
        'nextTreatmentDate': treatmentData['next_treatment_date'],
        'followupInstructions': treatmentData['followup_instructions'],
        'notes': treatmentData['notes'],
        if (treatmentData['batch_number'] != null) 'batchNumber': treatmentData['batch_number'],
        if (treatmentData['vet_name'] != null) 'vetName': treatmentData['vet_name'],
        if (treatmentData['cost'] != null) 'cost': treatmentData['cost'],
        if (treatmentData['withdrawal_days'] != null) 'withdrawalDays': treatmentData['withdrawal_days'],
      };
      apiPayload.removeWhere((key, value) => value == null);
      final r = await ApiClient.post('/treatments', apiPayload);
      return {'success': true, 'message': 'Treatment saved successfully', 'data': r};
    } catch (e) {
      debugPrint('❌ Error submitting treatment: $e');
      throw Exception('Failed to submit treatment');
    }
  }

  static Future<List<Map<String, dynamic>>> getTreatmentsByCow(String cowTag) async {
    try {
      final r = await ApiClient.get('/treatments/cow/$cowTag');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getAllTreatments() async {
    try {
      final r = await ApiClient.get('/treatments');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Herd-wide treatment counts for the summary tiles, computed by the server
  /// (three count-only requests) so they stay correct while the list itself
  /// is loaded page by page.
  static Future<Map<String, int>> getTreatmentCounts() async {
    Future<int> count(String filter) async {
      try {
        // getRaw: ApiClient.get would strip the `pagination` block
        final r = await ApiClient.getRaw('/treatments?limit=1&include_total=true$filter');
        if (r is Map && r['pagination'] is Map) {
          return ((r['pagination'] as Map)['total_records'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
      return 0;
    }
    final res = await Future.wait([
      count(''),
      count('&requires_followup=true'),
      count('&withdrawal_active=true'),
    ]);
    return {'total': res[0], 'followup': res[1], 'withdrawal': res[2]};
  }

  static Future<List<Map<String, dynamic>>> getFollowUpTreatments() async {
    try {
      final r = await ApiClient.get('/treatments/followups');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<bool> deleteTreatment(String treatmentId) async {
    try {
      final r = await ApiClient.delete('/treatments/$treatmentId');
      if (r is Map) return r['success'] == true;
      return r != null;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getWithdrawalActive() async {
    try {
      final r = await ApiClient.get('/treatments/withdrawal-active');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  // Uses PATCH since there is no PUT /api/treatments/:id endpoint
  static Future<bool> updateTreatment(String id, Map<String, dynamic> data) async {
    try {
      final r = await ApiClient.patch('/treatments/$id', data);
      return r != null;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> markFollowUpComplete(String id) async {
    try {
      final r = await ApiClient.patch('/treatments/$id', {'requiresFollowup': false});
      return r != null;
    } catch (_) {
      return false;
    }
  }
}
