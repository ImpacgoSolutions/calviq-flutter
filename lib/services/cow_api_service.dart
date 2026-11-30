// import 'dart:convert';
// import 'package:http/http.dart' as http;
// import '../models/block_model.dart';
// import '../models/cow_model.dart';
// import '../utils/constants.dart';
// import '../services/auth/api_client.dart';
// import '../services/auth/auth_service.dart';

// class CowApiService {
//   static Future<String> addCow(Map<String, dynamic> data) async {
//     try {
//       final response = await ApiClient.post(ApiConstants.cows, data);
//       print("✅ FULL COW RESPONSE: $response");
//       final cowId = response?['data']?['cow_id']?.toString() ??
//           response?['data']?['id']?.toString() ??
//           response?['cow_id']?.toString() ??
//           response?['id']?.toString() ??
//           '';
//       print("🐄 EXTRACTED COW ID: $cowId");
//       if (cowId.isEmpty) throw Exception('Cow ID not found in response');
//       return cowId;
//     } catch (e) {
//       throw Exception("Failed to add cow: $e");
//     }
//   }

//   static Future<String?> addCalf(Map<String, dynamic> data) async {
//     try {
//       if ((data['tag_number'] ?? '').toString().trim().isEmpty) {
//         throw Exception('Calf tag_number is required');
//       }
//       if ((data['birth_date'] ?? '').toString().trim().isEmpty) {
//         throw Exception('Calf birth_date is required');
//       }
//       if ((data['parent_cow_id'] ?? '').toString().trim().isEmpty) {
//         throw Exception('Calf parent_cow_id is required');
//       }

//       final response = await ApiClient.post(ApiConstants.calves, data);
//       print("✅ FULL CALF RESPONSE: $response");

//       final calfId = response?['data']?['id']?.toString() ??
//           response?['id']?.toString() ??
//           '';

//       print("🐣 EXTRACTED CALF ID: $calfId");
//       return calfId.isEmpty ? null : calfId;
//     } catch (e) {
//       throw Exception("Failed to add calf: $e");
//     }
//   }

//   static Future<void> updateCow(String cowId, Map<String, dynamic> data) async {
//     try {
//       final calfData = data.remove('calf') as Map<String, dynamic>?;

//       await ApiClient.put("${ApiConstants.cows}/$cowId", data);
//       print("✅ COW UPDATED: $cowId");

//       if (calfData != null && calfData.isNotEmpty) {
//         calfData['parent_cow_id'] = cowId;
//         calfData
//             .removeWhere((_, v) => v == null || v.toString().trim().isEmpty);

//         final calfId = calfData.containsKey('id')
//             ? calfData.remove('id')?.toString()
//             : null;

//         if (calfId != null && calfId.isNotEmpty) {
//           await ApiClient.put("${ApiConstants.calves}/$calfId", calfData);
//           print("✅ CALF UPDATED: $calfId");
//         } else if (calfData.isNotEmpty) {
//           await addCalf(calfData);
//           print("✅ NEW CALF CREATED for cow $cowId");
//         }
//       }
//     } catch (e) {
//       throw Exception("Failed to update cow: $e");
//     }
//   }

//   static Future<List<Map<String, dynamic>>> getAdultCows() async {
//     try {
//       final token = await AuthService.getAuthToken();
//       final url = '${ApiConstants.baseUrl}/cows/adults';
//       final response = await http.get(
//         Uri.parse(url),
//         headers: {
//           'Authorization': 'Bearer $token',
//           'Content-Type': 'application/json',
//         },
//       );
//       if (response.statusCode == 200) {
//         final data = jsonDecode(response.body);
//         if (data is List) return List<Map<String, dynamic>>.from(data);
//         if (data is Map && data.containsKey('data')) {
//           return List<Map<String, dynamic>>.from(data['data']);
//         }
//         return [];
//       } else {
//         throw Exception('Failed to load adult cows: ${response.statusCode}');
//       }
//     } catch (e) {
//       print('Error loading adult cows: $e');
//       return [];
//     }
//   }

//   static Future<List<Block>> getBlocks() async {
//     try {
//       final response = await ApiClient.get(ApiConstants.blocks);
//       if (response == null) return [];
//       List dataList = [];
//       if (response is List) {
//         dataList = response;
//       } else if (response is Map && response.containsKey('data')) {
//         dataList = response['data'] as List;
//       } else if (response is Map && response.containsKey('success')) {
//         dataList = response['data'] as List? ?? [];
//       } else {
//         return [];
//       }
//       return dataList
//           .map((e) => Block(
//                 id: e['id']?.toString() ?? '',
//                 name: e['block_name']?.toString() ?? 'Unknown',
//                 animalCount: _toInt(e['animal_count']),
//                 capacity: _toInt(e['capacity']),
//               ))
//           .toList();
//     } catch (e) {
//       throw Exception("Failed to fetch blocks: $e");
//     }
//   }

//   static Future<List<CowData>> getCows() async {
//     try {
//       print("🐄 Fetching cows from ${ApiConstants.cows} endpoint...");
//       final response = await ApiClient.get(ApiConstants.cows);
//       print("📡 Raw response from cows: $response");

//       if (response == null) {
//         print("⚠️ Cows response is null");
//         return [];
//       }

//       List rawList = [];
//       if (response is List) {
//         rawList = response;
//         print("✅ Cows response is a List, length: ${rawList.length}");
//       } else if (response is Map && response.containsKey('data')) {
//         rawList = response['data'] as List? ?? [];
//         print("✅ Cows response is Map with 'data', length: ${rawList.length}");
//       } else {
//         print(
//             "⚠️ Unexpected cows response format: ${response.runtimeType} → $response");
//         return [];
//       }

//       print("📦 Parsing ${rawList.length} cows...");
//       final cows = rawList.map((json) {
//         print("   Parsing cow: ${json['tag_number']} status:${json['status']}");
//         if (json is Map<String, dynamic>) return CowData.fromJson(json);
//         return CowData(
//           id: '',
//           tagNumber: '',
//           breed: 'Unknown',
//           status: 'Unknown',
//           blockId: '',
//           lactationCount: 0,
//         );
//       }).toList();

//       print("🐄 Successfully parsed ${cows.length} cows");
//       return cows;
//     } catch (e) {
//       print("❌ Error fetching cows: $e");
//       return [];
//     }
//   }

//   static Future<CowData?> getCalfById(String id) async {
//     try {
//       final response = await ApiClient.get('/calves/$id');
//       if (response == null) return null;
//       Map<String, dynamic> calfData;
//       if (response is Map && response.containsKey('data')) {
//         calfData = response['data'] as Map<String, dynamic>;
//       } else if (response is Map) {
//         calfData = response as Map<String, dynamic>;
//       } else {
//         return null;
//       }
//       return CowData.fromCalfJson(calfData);
//     } catch (e) {
//       throw Exception('Failed to fetch calf: $e');
//     }
//   }

//   static Future<List<CowData>> getCalves() async {
//     try {
//       print("🐣 Fetching calves from /calves endpoint...");
//       final response = await ApiClient.get('/calves');
//       print("📡 Raw response from /calves: $response");

//       if (response == null) {
//         print("⚠️ Response is null");
//         return [];
//       }

//       List rawList = [];
//       if (response is List) {
//         rawList = response;
//         print("✅ Response is a List, length: ${rawList.length}");
//       } else if (response is Map && response.containsKey('data')) {
//         rawList = response['data'] as List? ?? [];
//         print("✅ Response is Map with 'data' key, length: ${rawList.length}");
//       } else {
//         print("⚠️ Unexpected response format: ${response.runtimeType}");
//         return [];
//       }

//       print("📦 Parsing ${rawList.length} calves...");
//       final calves = rawList.map((json) {
//         print("   Parsing calf: ${json['tag_number']}");
//         return CowData.fromCalfJson(json as Map<String, dynamic>);
//       }).toList();

//       print("🐣 Successfully parsed ${calves.length} calves");
//       return calves;
//     } catch (e) {
//       print("❌ Error fetching calves: $e");
//       return [];
//     }
//   }

//   static Future<CowData?> getCowById(String id) async {
//     try {
//       final response = await ApiClient.get("${ApiConstants.cows}/$id");
//       if (response == null) return null;
//       Map<String, dynamic> cowData;
//       if (response is Map && response.containsKey('data')) {
//         cowData = response['data'] as Map<String, dynamic>;
//       } else if (response is Map) {
//         cowData = response as Map<String, dynamic>;
//       } else {
//         return null;
//       }
//       return CowData.fromJson(cowData);
//     } catch (e) {
//       throw Exception("Failed to fetch cow: $e");
//     }
//   }

//   static Future<void> deleteCow(String id) async {
//     try {
//       await ApiClient.delete("${ApiConstants.cows}/$id");
//     } catch (e) {
//       throw Exception("Failed to delete cow: $e");
//     }
//   }

//   static Future<List<CowData>> getCowsByBlock(String blockId) async {
//     try {
//       final allCows = await getCows();
//       return allCows.where((cow) => cow.blockId == blockId).toList();
//     } catch (e) {
//       throw Exception("Failed to fetch cows by block: $e");
//     }
//   }

//   static Future<List<CowData>> getCowsByStatus(String status) async {
//     try {
//       final allCows = await getCows();
//       return allCows
//           .where((cow) => cow.status.toLowerCase() == status.toLowerCase())
//           .toList();
//     } catch (e) {
//       throw Exception("Failed to fetch cows by status: $e");
//     }
//   }

//   static Future<List<CowData>> searchCows(String query) async {
//     try {
//       final allCows = await getCows();
//       if (query.isEmpty) return allCows;
//       final lowerQuery = query.toLowerCase();
//       return allCows.where((cow) {
//         return cow.tagNumber.toLowerCase().contains(lowerQuery) ||
//             cow.breed.toLowerCase().contains(lowerQuery) ||
//             (cow.serialNumber?.toLowerCase().contains(lowerQuery) ?? false);
//       }).toList();
//     } catch (e) {
//       throw Exception("Failed to search cows: $e");
//     }
//   }

//   static Future<int> getCowCount() async {
//     try {
//       final cows = await getCows();
//       return cows.length;
//     } catch (e) {
//       return 0;
//     }
//   }

//   static Future<Map<String, int>> getStatusStatistics() async {
//     try {
//       final cows = await getCows();
//       final Map<String, int> stats = {};
//       for (final cow in cows) {
//         final status = cow.status.toLowerCase();
//         stats[status] = (stats[status] ?? 0) + 1;
//       }
//       return stats;
//     } catch (e) {
//       return {};
//     }
//   }

//   static int _toInt(dynamic value) {
//     if (value == null) return 0;
//     if (value is int) return value;
//     if (value is String) return int.tryParse(value) ?? 0;
//     if (value is double) return value.toInt();
//     if (value is num) return value.toInt();
//     return 0;
//   }
// }

// lib/services/cow_api_service.dart
// DAIRYPRO HERD MANAGEMENT V2 — PRODUCTION API SERVICE
//
// Existing methods: UNCHANGED signatures (getCows, addCow, updateCow, etc.)
// New methods: route to new backend endpoints from herd_routes.js

import '../models/block_model.dart';
import '../models/cow_model.dart';
import '../utils/constants.dart';
import '../services/auth/api_client.dart';

class CowApiService {
  // ================================================================
  //  EXISTING METHODS — UNCHANGED SIGNATURES
  // ================================================================

  static Future<String> addCow(Map<String, dynamic> data) async {
    try {
      final response = await ApiClient.post(ApiConstants.cows, data);
      if (response is Map && response['queued'] == true) return 'offline_pending';
      final cowId = response?['cow_id']?.toString() ??
          response?['id']?.toString() ?? '';
      if (cowId.isEmpty) throw Exception('Cow ID not found in response');
      return cowId;
    } catch (e) {
      throw Exception("Failed to add cow: $e");
    }
  }

  static Future<String?> addCalf(Map<String, dynamic> data) async {
    try {
      final response = await ApiClient.post(ApiConstants.calves, data);
      final calfId = response?['id']?.toString() ?? '';
      return calfId.isEmpty ? null : calfId;
    } catch (e) {
      throw Exception("Failed to add calf: $e");
    }
  }

  static Future<void> updateCow(String cowId, Map<String, dynamic> data) async {
    try {
      final calfData = data.remove('calf') as Map<String, dynamic>?;
      await ApiClient.put("${ApiConstants.cows}/$cowId", data);
      if (calfData != null && calfData.isNotEmpty) {
        calfData['parent_cow_id'] = cowId;
        calfData.removeWhere((_, v) => v == null || v.toString().trim().isEmpty);
        final calfId = calfData.containsKey('id') ? calfData.remove('id')?.toString() : null;
        if (calfId != null && calfId.isNotEmpty) {
          await ApiClient.put("${ApiConstants.calves}/$calfId", calfData);
        } else if (calfData.isNotEmpty) {
          await addCalf(calfData);
        }
      }
    } catch (e) {
      throw Exception("Failed to update cow: $e");
    }
  }

  static Future<List<Map<String, dynamic>>> getAdultCows() async {
    try {
      final data = await ApiClient.get('/cows/adults');
      if (data == null) return [];
      if (data is List) return List<Map<String, dynamic>>.from(data);
      if (data is Map) return [];
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Block>> getBlocks() async {
    try {
      final response = await ApiClient.get(ApiConstants.blocks);
      if (response == null) return [];
      final List raw = response is List ? response : [];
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

  static Future<List<CowData>> getCows() async {
    try {
      final response = await ApiClient.get(ApiConstants.cows);
      if (response == null) return [];
      List rawList = response is List ? response : [];
      return rawList.whereType<Map<String, dynamic>>().map((j) => CowData.fromJson(j)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<CowData?> getCowById(String id) async {
    try {
      final response = await ApiClient.get("${ApiConstants.cows}/$id");
      if (response == null) return null;
      return CowData.fromJson(response as Map<String, dynamic>);
    } catch (e) {
      throw Exception("Failed to fetch cow: $e");
    }
  }

  static Future<CowData?> getCalfById(String id) async {
    try {
      final response = await ApiClient.get('/calves/$id');
      if (response == null) return null;
      return CowData.fromCalfJson(response as Map<String, dynamic>);
    } catch (e) {
      throw Exception('Failed to fetch calf: $e');
    }
  }

  static Future<List<CowData>> getCalves() async {
    try {
      final response = await ApiClient.get('/calves');
      if (response == null) return [];
      List rawList = response is List ? response : [];
      return rawList.whereType<Map<String, dynamic>>().map((j) => CowData.fromCalfJson(j)).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> deleteCow(String id) async {
    await ApiClient.delete("${ApiConstants.cows}/$id");
  }

  static Future<List<CowData>> searchCows(String query) async {
    final allCows = await getCows();
    if (query.isEmpty) return allCows;
    final q = query.toLowerCase();
    return allCows.where((c) =>
      c.tagNumber.toLowerCase().contains(q) ||
      c.breed.toLowerCase().contains(q) ||
      (c.serialNumber?.toLowerCase().contains(q) ?? false)
    ).toList();
  }

  // ================================================================
  //  NEW: FULL PROFILE (uses cow_full_profile VIEW)
  // ================================================================
  static Future<CowData?> getCowFullProfile(String id) async {
    try {
      final response = await ApiClient.get("/cows/$id/full-profile");
      if (response == null) return await getCowById(id); // fallback
      return CowData.fromJson(response as Map<String, dynamic>);
    } catch (e) {
      return await getCowById(id); // graceful fallback
    }
  }

  // ================================================================
  //  NEW: LINEAGE
  // ================================================================
  static Future<Map<String, dynamic>> getCowLineage(String cowId) async {
    try {
      final r = await ApiClient.get("/cows/$cowId/lineage");
      return r is Map<String, dynamic> ? Map<String, dynamic>.from(r) : {};
    } catch (e) {
      return {};
    }
  }

  // ================================================================
  //  NEW: HERD GROUPS
  // ================================================================
  static Future<Map<String, int>> getHerdGroupCounts() async {
    try {
      final r = await ApiClient.get("/herd/groups/counts");
      if (r is Map) {
        return Map<String, int>.from(
          r.map((k, v) => MapEntry(k.toString(), int.tryParse(v.toString()) ?? 0))
        );
      }
      return {};
    } catch (e) {
      return {};
    }
  }

  static Future<List<CowData>> getCowsByGroup(HerdGroup group) async {
    if (group == HerdGroup.calves) return getCalves();
    try {
      final r = await ApiClient.get("/herd/groups/${group.apiKey}/cows");
      if (r is List) {
        return r.whereType<Map<String, dynamic>>().map((j) => CowData.fromJson(j)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// Paginated list endpoint for a herd group (use with
  /// PaginatedListController). Calves live in their own table → /calves
  /// (rows need CowData.fromCalfJson); other groups → cow_full_profile rows.
  static String herdGroupCowsEndpoint(HerdGroup group) =>
      group == HerdGroup.calves ? '/calves' : '/herd/groups/${group.apiKey}/cows';

  static Future<int> batchMoveCows({required String groupType, String? targetBlockId, String? targetPaddock}) async {
    try {
      final r = await ApiClient.post("/herd/groups/move-batch", {
        'group_type': groupType,
        if (targetBlockId != null) 'target_block_id': targetBlockId,
        if (targetPaddock != null) 'target_paddock': targetPaddock,
      });
      return r?['count'] ?? 0;
    } catch (e) {
      return 0;
    }
  }

  // ================================================================
  //  NEW: HERD EVENTS (lifecycle timeline)
  // ================================================================
  /// Paginated timeline endpoints (newest first) for PaginatedListController;
  /// rows → HerdEvent.fromJson.
  static String cowEventsEndpoint(String cowId) => '/herd-events/cow/$cowId';
  static String calfEventsEndpoint(String calfId) => '/herd-events/calf/$calfId';

  static Future<List<HerdEvent>> getCowEvents(String cowId) async {
    try {
      final r = await ApiClient.get("/herd-events/cow/$cowId");
      if (r is List) {
        return r.whereType<Map<String, dynamic>>().map((j) => HerdEvent.fromJson(j)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<List<HerdEvent>> getCalfEvents(String calfId) async {
    try {
      final r = await ApiClient.get("/herd-events/calf/$calfId");
      if (r is List) {
        return r.whereType<Map<String, dynamic>>().map((j) => HerdEvent.fromJson(j)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // ================================================================
  //  NEW: LIFECYCLE — calving, dry-off, cull, sell
  // ================================================================
  static Future<Map<String, dynamic>> logCalving({
    required String cowId, String? calvingDate, int? calvingEase,
    Map<String, dynamic>? calfData, String? notes,
  }) async {
    try {
      final r = await ApiClient.post("/herd/calving", {
        'cow_id': cowId,
        if (calvingDate != null) 'calving_date': calvingDate,
        if (calvingEase != null) 'calving_ease': calvingEase,
        if (calfData != null) 'calf_data': calfData,
        if (notes != null) 'notes': notes,
      });
      return r ?? {};
    } catch (e) {
      throw Exception('Failed to log calving: $e');
    }
  }

  static Future<void> logDryOff({required String cowId, String? date, String? notes}) async {
    await ApiClient.post("/herd/dry-off", {'cow_id': cowId, if (date != null) 'dry_off_date': date, if (notes != null) 'notes': notes});
  }

  static Future<void> logCulling({required String cowId, required String reason, String? date, String? notes}) async {
    await ApiClient.post("/herd/cull", {'cow_id': cowId, 'reason': reason, if (date != null) 'cull_date': date, if (notes != null) 'notes': notes});
  }

  static Future<void> logSale({required String cowId, String? buyer, double? price, String? date, String? notes}) async {
    await ApiClient.post("/herd/sell", {'cow_id': cowId, if (buyer != null) 'buyer': buyer, if (price != null) 'price': price, if (date != null) 'sale_date': date, if (notes != null) 'notes': notes});
  }

  // ================================================================
  //  NEW: REPRODUCTION
  // ================================================================
  static Future<void> logHeatDetection({required String cowId, String? date, int? intensity, List<String>? signs, String? notes}) async {
    await ApiClient.post("/reproduction/heat", {
      'cow_id': cowId, if (date != null) 'heat_date': date, if (intensity != null) 'heat_intensity': intensity,
      if (signs != null) 'heat_signs': signs, if (notes != null) 'notes': notes,
    });
  }

  static Future<void> logService({
    required String cowId, String serviceType = 'ai', String? date, String? bullCode,
    String? semenBatch, String? technician, int? serviceNumber, double? strawCost, String? notes,
  }) async {
    await ApiClient.post("/reproduction/service", {
      'cow_id': cowId, 'service_type': serviceType, if (date != null) 'service_date': date,
      if (bullCode != null) 'bull_code': bullCode, if (semenBatch != null) 'semen_batch': semenBatch,
      if (technician != null) 'technician': technician, if (serviceNumber != null) 'service_number': serviceNumber,
      if (strawCost != null) 'straw_cost': strawCost, if (notes != null) 'notes': notes,
    });
  }

  static Future<void> logPregnancyCheck({
    required String cowId, required String result, String? date, String? method,
    int? pregDays, String? expectedCalvingDate, String? notes,
  }) async {
    await ApiClient.post("/reproduction/pregnancy-check", {
      'cow_id': cowId, 'result': result, if (date != null) 'check_date': date,
      if (method != null) 'method': method, if (pregDays != null) 'preg_days': pregDays,
      if (expectedCalvingDate != null) 'expected_calving_date': expectedCalvingDate,
      if (notes != null) 'notes': notes,
    });
  }

  static Future<List<ReproductionRecord>> getReproductionHistory(String cowId) async {
    try {
      final r = await ApiClient.get("/reproduction/cow/$cowId");
      if (r is List) {
        return r.whereType<Map<String, dynamic>>().map((j) => ReproductionRecord.fromJson(j)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> getReproductionKpis() async {
    try {
      final r = await ApiClient.get("/reproduction/kpis");
      return r is Map<String, dynamic> ? Map<String, dynamic>.from(r) : {};
    } catch (e) {
      return {};
    }
  }

  // ================================================================
  //  NEW: BCS & WEIGHT
  // ================================================================
  static Future<void> logBcs({
    required String cowId, required double score, int? lamenessScore,
    int? hygieneScore, String? date, String? scorerName, String? notes,
  }) async {
    await ApiClient.post("/bcs", {
      'cow_id': cowId, 'bcs_score': score,
      if (lamenessScore != null) 'lameness_score': lamenessScore,
      if (hygieneScore != null) 'hygiene_score': hygieneScore,
      if (date != null) 'score_date': date,
      if (scorerName != null) 'scorer_name': scorerName,
      if (notes != null) 'notes': notes,
    });
  }

  static Future<List<BcsRecord>> getBcsHistory(String cowId) async {
    try {
      final r = await ApiClient.get("/bcs/cow/$cowId");
      if (r is List) {
        return r.whereType<Map<String, dynamic>>().map((j) => BcsRecord.fromJson(j)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<void> logWeight({
    String? cowId, String? calfId, required double weightKg,
    String? date, String? dataSource, String? notes,
  }) async {
    await ApiClient.post("/weight", {
      if (cowId != null) 'cow_id': cowId, if (calfId != null) 'calf_id': calfId,
      'weight_kg': weightKg, if (date != null) 'weigh_date': date,
      if (dataSource != null) 'data_source': dataSource, if (notes != null) 'notes': notes,
    });
  }

  // ================================================================
  //  NEW: CALF — colostrum, weaning
  // ================================================================
  static Future<void> logColostrum({required String calfId, double? volumeL, String? date, String? notes}) async {
    await ApiClient.post("/calves/$calfId/colostrum", {
      if (volumeL != null) 'volume_l': volumeL, if (date != null) 'colostrum_date': date, if (notes != null) 'notes': notes,
    });
  }

  static Future<void> logWeaning({required String calfId, String? date, double? weaningWeightKg, String? notes}) async {
    await ApiClient.post("/calves/$calfId/wean", {
      if (date != null) 'weaning_date': date, if (weaningWeightKg != null) 'weaning_weight_kg': weaningWeightKg,
      if (notes != null) 'notes': notes,
    });
  }

  // ================================================================
  //  NEW: MOVEMENTS
  // ================================================================
  static Future<void> logMovement({
    String? cowId, String? calfId, String? toPaddock, String? toShed,
    String? toBlockId, double? latitude, double? longitude,
    String dataSource = 'manual', String? reason,
  }) async {
    await ApiClient.post("/movements", {
      if (cowId != null) 'cow_id': cowId, if (calfId != null) 'calf_id': calfId,
      if (toPaddock != null) 'to_paddock': toPaddock, if (toShed != null) 'to_shed': toShed,
      if (toBlockId != null) 'to_block_id': toBlockId,
      if (latitude != null) 'latitude': latitude, if (longitude != null) 'longitude': longitude,
      'data_source': dataSource, if (reason != null) 'reason': reason,
    });
  }

  static Future<List<Map<String, dynamic>>> getMovementHistory(String cowId) async {
    try {
      final r = await ApiClient.get("/movements/cow/$cowId");
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (e) {
      return [];
    }
  }

  // ================================================================
  //  NEW: PADDOCKS
  // ================================================================
  static Future<List<Map<String, dynamic>>> getPaddocks() async {
    try {
      final r = await ApiClient.get("/paddocks");
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<void> createPaddock({required String name, String type = 'paddock', int? capacity, double? areaAcres}) async {
    await ApiClient.post("/paddocks", {'name': name, 'paddock_type': type, if (capacity != null) 'capacity': capacity, if (areaAcres != null) 'area_acres': areaAcres});
  }

  // ================================================================
  //  NEW: ALERTS ENGINE
  // ================================================================
  static Future<Map<String, dynamic>> getAlerts() async {
    try {
      final r = await ApiClient.get('/alerts/pending');
      if (r is Map<String, dynamic>) return r;
      return {'total': 0, 'alerts': [], 'summary': {}};
    } catch (e) {
      return {'total': 0, 'alerts': [], 'summary': {}};
    }
  }

  // ================================================================
  //  NEW: WEIGHT HISTORY
  // ================================================================
  static Future<List<Map<String, dynamic>>> getWeightHistory({String? cowId, String? calfId}) async {
    if (cowId == null && calfId == null) return [];
    try {
      final endpoint = cowId != null ? '/weight/cow/$cowId' : '/weight/calf/$calfId';
      final r = await ApiClient.get(endpoint);
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (e) {
      return [];
    }
  }

  // ================================================================
  //  NEW: UPCOMING CALVING
  // ================================================================
  static Future<List<Map<String, dynamic>>> getUpcomingCalving({int days = 30}) async {
    try {
      final r = await ApiClient.get('/reproduction/upcoming-calving?days=$days');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (e) {
      return [];
    }
  }

  // Helper
  static int _toInt(dynamic v) { if (v is int) return v; if (v is num) return v.toInt(); if (v is String) return int.tryParse(v) ?? 0; return 0; }
}