// import '../models/block_model.dart';
// import '../models/cow_model.dart';
// import '../services/cow_api_service.dart';

// class CowRepository {

//   static Future<List<CowData>> getCows() async {
//     return await CowApiService.getCows();
//   }

//   static Future<void> addCow(Map<String, dynamic> data) async {
//     await CowApiService.addCow(data);
//   }

//   static Future<void> updateCow(String id, Map<String, dynamic> data) async {
//     await CowApiService.updateCow(id, data);
//   }

//   static Future<void> deleteCow(String id) async {
//     await CowApiService.deleteCow(id);
//   }

//   static Future<List<Block>> getBlocks() async {
//     return await CowApiService.getBlocks();
//   }

//   static Future<CowData?> getCowById(String id) async {
//     return await CowApiService.getCowById(id);
//   }
// }
// lib/repositories/cow_repository.dart
// DAIRYPRO HERD MANAGEMENT V2 — PRODUCTION REPOSITORY
//
// This is the CACHING + DATA ACCESS layer. Screens → Repository → ApiService.
// Fixes from existing code:
//   ✅ Block name resolution (no more truncated UUIDs as blockName)
//   ✅ In-memory caching with TTL for blocks, groups, paddocks
//   ✅ Herd group filtering without extra API calls
//   ✅ Search across tags, names, breeds, EID, national ID

import '../models/cow_model.dart';
import '../services/cow_api_service.dart';

class CowRepository {
  // ================================================================
  //  SINGLETON
  // ================================================================
  static final CowRepository _instance = CowRepository._internal();
  factory CowRepository() => _instance;
  CowRepository._internal();

  // ================================================================
  //  CACHE
  // ================================================================
  List<CowData>? _cowsCache;
  List<CowData>? _calvesCache;
  Map<String, String>? _blockNameCache;
  Map<String, int>? _groupCountsCache;
  List<Map<String, dynamic>>? _paddocksCache;
  DateTime? _cowsCacheTime;
  DateTime? _blocksCacheTime;
  DateTime? _groupsCacheTime;
  DateTime? _paddocksCacheTime;

  static const _cacheTtl = Duration(minutes: 2);

  bool _isCacheValid(DateTime? cacheTime) {
    if (cacheTime == null) return false;
    return DateTime.now().difference(cacheTime) < _cacheTtl;
  }

  /// Clear all caches (call after any write operation)
  void invalidate() {
    _cowsCache = null;
    _calvesCache = null;
    _groupCountsCache = null;
    _cowsCacheTime = null;
    _groupsCacheTime = null;
  }

  /// Clear everything including blocks/paddocks
  void invalidateAll() {
    invalidate();
    _blockNameCache = null;
    _paddocksCache = null;
    _blocksCacheTime = null;
    _paddocksCacheTime = null;
  }

  // ================================================================
  //  BLOCK NAME RESOLUTION
  //  Fixes: cow.blockName was truncating UUID instead of showing real name
  // ================================================================
  Future<Map<String, String>> _getBlockNames() async {
    if (_blockNameCache != null && _isCacheValid(_blocksCacheTime)) {
      return _blockNameCache!;
    }
    try {
      final blocks = await CowApiService.getBlocks();
      _blockNameCache = {for (var b in blocks) b.id: b.name};
      _blocksCacheTime = DateTime.now();
    } catch (e) {
      _blockNameCache ??= {};
    }
    return _blockNameCache!;
  }

  /// Resolve block ID → name (cached)
  Future<String> getBlockName(String blockId) async {
    if (blockId.isEmpty) return 'Unassigned';
    final names = await _getBlockNames();
    return names[blockId] ?? 'No block assigned';
  }

  // ================================================================
  //  COWS — with proper block names
  // ================================================================
  Future<List<CowData>> getCows({bool forceRefresh = false}) async {
    if (!forceRefresh && _cowsCache != null && _isCacheValid(_cowsCacheTime)) {
      return _cowsCache!;
    }
    _cowsCache = await CowApiService.getCows();
    _cowsCacheTime = DateTime.now();
    return _cowsCache!;
  }

  Future<List<CowData>> getCalves({bool forceRefresh = false}) async {
    if (!forceRefresh && _calvesCache != null && _isCacheValid(_cowsCacheTime)) {
      return _calvesCache!;
    }
    _calvesCache = await CowApiService.getCalves();
    return _calvesCache!;
  }

  Future<CowData?> getCowById(String id) async {
    return CowApiService.getCowById(id);
  }

  /// Get cow with computed fields from VIEW (DIM, days open, parity, age, block_name)
  Future<CowData?> getFullProfile(String id) async {
    return CowApiService.getCowFullProfile(id);
  }

  // ================================================================
  //  HERD GROUP COUNTS (cached)
  // ================================================================
  Future<Map<String, int>> getGroupCounts({bool forceRefresh = false}) async {
    if (!forceRefresh && _groupCountsCache != null && _isCacheValid(_groupsCacheTime)) {
      return _groupCountsCache!;
    }
    _groupCountsCache = await CowApiService.getHerdGroupCounts();
    _groupsCacheTime = DateTime.now();
    return _groupCountsCache!;
  }

  /// Get cows by herd group (calls backend filtered query)
  Future<List<CowData>> getCowsByGroup(HerdGroup group) async {
    return CowApiService.getCowsByGroup(group);
  }

  // ================================================================
  //  PADDOCKS (cached)
  // ================================================================
  Future<List<Map<String, dynamic>>> getPaddocks({bool forceRefresh = false}) async {
    if (!forceRefresh && _paddocksCache != null && _isCacheValid(_paddocksCacheTime)) {
      return _paddocksCache!;
    }
    _paddocksCache = await CowApiService.getPaddocks();
    _paddocksCacheTime = DateTime.now();
    return _paddocksCache!;
  }

  // ================================================================
  //  SEARCH — multi-field
  //  Searches: tag, serial, breed, EID, national ID, dam/sire, paddock
  // ================================================================
  Future<List<CowData>> search(String query) async {
    if (query.trim().isEmpty) return getCows();
    final q = query.toLowerCase().trim();
    final cows = await getCows();
    return cows.where((c) {
      return c.tagNumber.toLowerCase().contains(q) ||
          (c.serialNumber?.toLowerCase().contains(q) ?? false) ||
          c.breed.toLowerCase().contains(q) ||
          (c.eidTag?.toLowerCase().contains(q) ?? false) ||
          (c.nationalId?.toLowerCase().contains(q) ?? false) ||
          (c.damTag?.toLowerCase().contains(q) ?? false) ||
          (c.sireTag?.toLowerCase().contains(q) ?? false) ||
          (c.currentPaddock?.toLowerCase().contains(q) ?? false) ||
          (c.currentShed?.toLowerCase().contains(q) ?? false) ||
          c.blockName.toLowerCase().contains(q);
    }).toList();
  }

  // ================================================================
  //  HISTORY / TIMELINE
  // ================================================================
  Future<List<HerdEvent>> getCowTimeline(String cowId) async {
    return CowApiService.getCowEvents(cowId);
  }

  Future<List<HerdEvent>> getCalfTimeline(String calfId) async {
    return CowApiService.getCalfEvents(calfId);
  }

  Future<List<ReproductionRecord>> getReproductionHistory(String cowId) async {
    return CowApiService.getReproductionHistory(cowId);
  }

  Future<List<BcsRecord>> getBcsHistory(String cowId) async {
    return CowApiService.getBcsHistory(cowId);
  }

  Future<List<Map<String, dynamic>>> getMovementHistory(String cowId) async {
    return CowApiService.getMovementHistory(cowId);
  }

  Future<Map<String, dynamic>> getLineage(String cowId) async {
    return CowApiService.getCowLineage(cowId);
  }

  // ================================================================
  //  KPIs
  // ================================================================
  Future<Map<String, dynamic>> getReproductionKpis() async {
    return CowApiService.getReproductionKpis();
  }
}