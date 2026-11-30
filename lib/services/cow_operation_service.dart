// import '../utils/constants.dart';
// import '../services/auth/api_client.dart';

// class CowOperationService {
//   /// ===============================
//   /// UPDATE COW
//   /// ===============================
//   static Future<Map<String, dynamic>> updateCow(
//     String cowId,
//     Map<String, dynamic> data,
//   ) async {
//     try {
//       print('🔄 Updating cow: $cowId');
//       print('📦 Request Data: $data');

//       final response = await ApiClient.put(
//         "${ApiConstants.cows}/$cowId",
//         data,
//       );

//       print('✅ Cow updated successfully');

//       return response ?? {};
//     } catch (e) {
//       print('❌ Update cow error: $e');
//       throw Exception("Failed to update cow: $e");
//     }
//   }

//   /// ===============================
//   /// DELETE COW
//   /// ===============================
//   static Future<void> deleteCow(String cowId) async {
//     try {
//       print('🔄 Deleting cow: $cowId');
//       await ApiClient.delete("${ApiConstants.cows}/$cowId");
//       print('✅ Cow deleted successfully');
//     } catch (e) {
//       print('❌ Delete cow error: $e');
//       throw Exception("Failed to delete cow: $e");
//     }
//   }

//   // Add to CowOperationService.dart
//   /// Report an issue for a cow
//   static Future<void> reportIssue(Map<String, dynamic> issueData) async {
//     try {
//       print('📡 Reporting issue: $issueData');
//       await ApiClient.post('/issues', issueData);
//       print('✅ Issue reported successfully');
//     } catch (e) {
//       print('❌ Report issue error: $e');
//       throw Exception("Failed to report issue: $e");
//     }
//   }

//   /// ===============================
//   /// MOVE COW TO ANOTHER BLOCK
//   /// ===============================
//   static Future<Map<String, dynamic>> moveCowToBlock(
//     String cowId,
//     String blockId,
//   ) async {
//     try {
//       print('🔄 Moving cow $cowId to block $blockId');

//       // Get existing cow data
//       final cowData = await ApiClient.get("${ApiConstants.cows}/$cowId");

//       // Build update payload – exclude columns that no longer exist in cows table
//       final Map<String, dynamic> updateData = {
//         'serial_number': cowData['serial_number'],
//         'tag_number': cowData['tag_number'],
//         'breed': cowData['breed'],
//         'age': cowData['age'],
//         'lactation_count': cowData['lactation_count'],
//         'status': cowData['status'],
//         'block_id': blockId,
//         'purchase_date': cowData['purchase_date'],
//         'purchase_area': cowData['purchase_area'],
//         'seller_name': cowData['seller_name'],
//         'seller_contact': cowData['seller_contact'],
//         'pregnancy_month': cowData['pregnancy_month'],
//         'delivery_date': cowData['delivery_date'],
//         'expected_delivery_date': cowData['expected_delivery_date'],
//         'has_calf': cowData['has_calf'],
//         // ❌ REMOVED: calf_gender, calf_age, is_newborn
//         'insurance_purchase_date': cowData['insurance_purchase_date'],
//         'insurance_expiry_date': cowData['insurance_expiry_date'],
//         'claim_value': cowData['claim_value'],
//         'premium_value': cowData['premium_value'],
//         'notes': cowData['notes'],
//       };

//       // Remove null values
//       updateData.removeWhere((key, value) => value == null);

//       print('📦 Final update data: $updateData');

//       final response = await ApiClient.put(
//         "${ApiConstants.cows}/$cowId",
//         updateData,
//       );

//       print('✅ Cow moved successfully');
//       return response ?? {};
//     } catch (e) {
//       print('❌ Move cow error: $e');
//       throw Exception("Failed to move cow: $e");
//     }
//   }

//   /// ===============================
//   /// LOG OPERATION NOTE
//   /// ===============================
//   static Future<void> logOperationNote(Map<String, dynamic> noteData) async {
//     try {
//       print('🔄 Logging operation note');
//       print('📦 Note data: $noteData');
//       await ApiClient.post("/operation-notes", noteData);
//       print('✅ Note logged successfully');
//     } catch (e) {
//       print('⚠️ Log note error: $e');
//       // Operation notes are optional – do not throw
//     }
//   }
// }

// lib/services/cow_operation_service.dart
// DAIRYPRO HERD MANAGEMENT V2 — PRODUCTION OPERATION SERVICE (FIXED)
//
// FIXES from v2.0:
//   ✅ Uses existing EventBus (String-based) instead of typed events
//   ✅ Restored logOperationNote() — used by cow_profile_screen, calf_profile_screen
//   ✅ Restored moveCowToBlock() — used by cow_profile_screen
//   ✅ Restored reportIssue() — used by cow_profile_screen
//   ✅ All existing screen dependencies satisfied

import '../models/cow_model.dart';
import '../utils/constants.dart';
import 'cow_api_service.dart';
import 'auth/api_client.dart';
import 'event_bus.dart';

class CowOperationService {
  // ================================================================
  //  EXISTING OPERATIONS — signatures unchanged, used by existing screens
  // ================================================================

  /// Update cow fields (partial update supported)
  static Future<Map<String, dynamic>> updateCow(
    String cowId,
    Map<String, dynamic> data,
  ) async {
    try {
      data.removeWhere((k, v) => v == null);
      final response = await ApiClient.put(
        "${ApiConstants.cows}/$cowId",
        data,
      );
      EventBus().fire('cow_list_changed');
      return response ?? {};
    } catch (e) {
      throw Exception("Failed to update cow: $e");
    }
  }

  /// Delete / deactivate a cow
  static Future<void> deleteCow(String cowId) async {
    try {
      await ApiClient.delete("${ApiConstants.cows}/$cowId");
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception("Failed to delete cow: $e");
    }
  }

  /// Report an issue for a cow
  static Future<void> reportIssue(Map<String, dynamic> issueData) async {
    try {
      await ApiClient.post('/issues', issueData);
    } catch (e) {
      throw Exception("Failed to report issue: $e");
    }
  }

  /// Move cow to another block — used by cow_profile_screen._performMove()
  static Future<Map<String, dynamic>> moveCowToBlock(
    String cowId,
    String blockId,
  ) async {
    try {
      // Get existing cow data
      final cowData = await ApiClient.get("${ApiConstants.cows}/$cowId");
      if (cowData == null || cowData is! Map<String, dynamic>) {
        throw Exception('Could not fetch cow data');
      }

      // Build update payload
      final Map<String, dynamic> updateData = {
        'serial_number': cowData['serial_number'],
        'tag_number': cowData['tag_number'],
        'breed': cowData['breed'],
        'age': cowData['age'],
        'lactation_count': cowData['lactation_count'],
        'status': cowData['status'],
        'block_id': blockId,
        'purchase_date': cowData['purchase_date'],
        'purchase_area': cowData['purchase_area'],
        'seller_name': cowData['seller_name'],
        'seller_contact': cowData['seller_contact'],
        'pregnancy_month': cowData['pregnancy_month'],
        'delivery_date': cowData['delivery_date'],
        'expected_delivery_date': cowData['expected_delivery_date'],
        'has_calf': cowData['has_calf'],
        'insurance_purchase_date': cowData['insurance_purchase_date'],
        'insurance_expiry_date': cowData['insurance_expiry_date'],
        'claim_value': cowData['claim_value'],
        'premium_value': cowData['premium_value'],
        'notes': cowData['notes'],
      };

      // Remove null values
      updateData.removeWhere((key, value) => value == null);

      final response = await ApiClient.put(
        "${ApiConstants.cows}/$cowId",
        updateData,
      );

      // Also log as a movement event via new API (non-blocking)
      try {
        await CowApiService.logMovement(
          cowId: cowId,
          toBlockId: blockId,
          dataSource: 'manual',
          reason: 'Block reassignment via profile',
        );
      } catch (_) {
        // Movement logging is supplementary — don't fail the move
      }

      EventBus().fire('cow_list_changed');
      return response ?? {};
    } catch (e) {
      throw Exception("Failed to move cow: $e");
    }
  }

  /// Log operation note — used by cow_profile_screen, calf_profile_screen
  static Future<void> logOperationNote(Map<String, dynamic> noteData) async {
    try {
      await ApiClient.post("/operation-notes", noteData);
    } catch (e) {
      // Operation notes are optional — do not throw
      // This silently fails if the endpoint doesn't exist yet
    }
  }

  /// Add a new cow with optional calf data
  static Future<String> addCow(Map<String, dynamic> cowData) async {
    try {
      cowData.removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty));

      final calfData = cowData.remove('calf') as Map<String, dynamic>?;

      final cowId = await CowApiService.addCow(cowData);

      if (calfData != null && calfData['tag_number'] != null) {
        calfData['parent_cow_id'] = cowId;
        calfData.removeWhere((k, v) => v == null || (v is String && v.trim().isEmpty));
        await CowApiService.addCalf(calfData);
      }

      EventBus().fire('cow_list_changed');
      return cowId;
    } catch (e) {
      throw Exception('Add cow failed: $e');
    }
  }

  // ================================================================
  //  NEW: LIFECYCLE OPERATIONS (Slide 4 — Lifecycle Event Tracking)
  // ================================================================

  /// Record a calving event with optional calf registration
  static Future<Map<String, dynamic>> recordCalving({
    required String cowId,
    String? calvingDate,
    int? calvingEase,
    Map<String, dynamic>? calfData,
    String? notes,
  }) async {
    try {
      final result = await CowApiService.logCalving(
        cowId: cowId,
        calvingDate: calvingDate,
        calvingEase: calvingEase,
        calfData: calfData,
        notes: notes,
      );
      EventBus().fire('cow_list_changed');
      return result;
    } catch (e) {
      throw Exception('Record calving failed: $e');
    }
  }

  /// Dry off a lactating cow — changes status to 'Dry'
  static Future<void> recordDryOff({
    required String cowId,
    String? dryOffDate,
    String? notes,
  }) async {
    try {
      await CowApiService.logDryOff(cowId: cowId, date: dryOffDate, notes: notes);
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record dry-off failed: $e');
    }
  }

  /// Cull a cow — deactivates the animal, records reason
  static Future<void> recordCulling({
    required String cowId,
    required String reason,
    String? cullDate,
    String? notes,
  }) async {
    try {
      await CowApiService.logCulling(
        cowId: cowId, reason: reason, date: cullDate, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record culling failed: $e');
    }
  }

  /// Sell a cow — deactivates animal, records buyer & price
  static Future<void> recordSale({
    required String cowId,
    String? buyer,
    double? price,
    String? saleDate,
    String? notes,
  }) async {
    try {
      await CowApiService.logSale(
        cowId: cowId, buyer: buyer, price: price, date: saleDate, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record sale failed: $e');
    }
  }

  // ================================================================
  //  NEW: REPRODUCTION OPERATIONS (Slide 4 — Reproduction Management)
  // ================================================================

  /// Log heat detection
  static Future<void> recordHeatDetection({
    required String cowId,
    String? date,
    int? intensity,
    List<String>? signs,
    String? notes,
  }) async {
    try {
      await CowApiService.logHeatDetection(
        cowId: cowId, date: date, intensity: intensity, signs: signs, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record heat failed: $e');
    }
  }

  /// Log AI or natural service
  static Future<void> recordService({
    required String cowId,
    String serviceType = 'ai',
    String? date,
    String? bullCode,
    String? semenBatch,
    String? technician,
    int? serviceNumber,
    double? strawCost,
    String? notes,
  }) async {
    try {
      await CowApiService.logService(
        cowId: cowId, serviceType: serviceType, date: date,
        bullCode: bullCode, semenBatch: semenBatch, technician: technician,
        serviceNumber: serviceNumber, strawCost: strawCost, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record service failed: $e');
    }
  }

  /// Log pregnancy check
  static Future<void> recordPregnancyCheck({
    required String cowId,
    required String result,
    String? date,
    String? method,
    int? pregDays,
    String? expectedCalvingDate,
    String? notes,
  }) async {
    try {
      await CowApiService.logPregnancyCheck(
        cowId: cowId, result: result, date: date, method: method,
        pregDays: pregDays, expectedCalvingDate: expectedCalvingDate, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record pregnancy check failed: $e');
    }
  }

  // ================================================================
  //  NEW: BCS & WEIGHT OPERATIONS
  // ================================================================

  /// Record Body Condition Score + optional lameness/hygiene
  static Future<void> recordBcs({
    required String cowId,
    required double bcsScore,
    int? lamenessScore,
    int? hygieneScore,
    String? date,
    String? scorerName,
    String? notes,
  }) async {
    try {
      await CowApiService.logBcs(
        cowId: cowId, score: bcsScore, lamenessScore: lamenessScore,
        hygieneScore: hygieneScore, date: date, scorerName: scorerName, notes: notes,
      );
    } catch (e) {
      throw Exception('Record BCS failed: $e');
    }
  }

  /// Record weight for cow or calf
  static Future<void> recordWeight({
    String? cowId,
    String? calfId,
    required double weightKg,
    String? date,
    String dataSource = 'manual',
    String? notes,
  }) async {
    try {
      await CowApiService.logWeight(
        cowId: cowId, calfId: calfId, weightKg: weightKg,
        date: date, dataSource: dataSource, notes: notes,
      );
    } catch (e) {
      throw Exception('Record weight failed: $e');
    }
  }

  // ================================================================
  //  NEW: CALF OPERATIONS
  // ================================================================

  /// Record colostrum administration
  static Future<void> recordColostrum({
    required String calfId,
    double? volumeL,
    String? date,
    String? notes,
  }) async {
    try {
      await CowApiService.logColostrum(
        calfId: calfId, volumeL: volumeL, date: date, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record colostrum failed: $e');
    }
  }

  /// Record weaning
  static Future<void> recordWeaning({
    required String calfId,
    String? date,
    double? weaningWeightKg,
    String? notes,
  }) async {
    try {
      await CowApiService.logWeaning(
        calfId: calfId, date: date, weaningWeightKg: weaningWeightKg, notes: notes,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record weaning failed: $e');
    }
  }

  // ================================================================
  //  NEW: MOVEMENT OPERATIONS
  // ================================================================

  /// Log animal movement to a new paddock/shed/block
  static Future<void> recordMovement({
    String? cowId,
    String? calfId,
    String? toPaddock,
    String? toShed,
    String? toBlockId,
    double? latitude,
    double? longitude,
    String dataSource = 'manual',
    String? reason,
  }) async {
    try {
      await CowApiService.logMovement(
        cowId: cowId, calfId: calfId, toPaddock: toPaddock, toShed: toShed,
        toBlockId: toBlockId, latitude: latitude, longitude: longitude,
        dataSource: dataSource, reason: reason,
      );
      EventBus().fire('cow_list_changed');
    } catch (e) {
      throw Exception('Record movement failed: $e');
    }
  }

  /// Batch move all cows in a group
  static Future<int> batchMoveGroup({
    required String groupType,
    String? targetBlockId,
    String? targetPaddock,
  }) async {
    try {
      final count = await CowApiService.batchMoveCows(
        groupType: groupType, targetBlockId: targetBlockId, targetPaddock: targetPaddock,
      );
      EventBus().fire('cow_list_changed');
      return count;
    } catch (e) {
      throw Exception('Batch move failed: $e');
    }
  }

  // ================================================================
  //  HELPERS
  // ================================================================

  /// Get full cow profile with computed fields
  static Future<CowData?> getFullProfile(String cowId) async {
    return CowApiService.getCowFullProfile(cowId);
  }

  /// Get herd group counts for dashboard
  static Future<Map<String, int>> getHerdOverview() async {
    return CowApiService.getHerdGroupCounts();
  }

  /// Get reproduction KPIs
  static Future<Map<String, dynamic>> getReproductionKpis() async {
    return CowApiService.getReproductionKpis();
  }
}