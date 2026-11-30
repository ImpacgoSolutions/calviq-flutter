// lib/services/block_api_service.dart

import '../services/auth/api_client.dart';

/// ===============================
/// BLOCK WITH STATS MODEL
/// ===============================
class BlockApiModel {
  final String id;
  final String blockName;
  final String blockType;
  final int capacity;
  final int animalCount;
  final int lactatingCount;
  final String initialStatus;

  BlockApiModel({
    required this.id,
    required this.blockName,
    required this.blockType,
    required this.capacity,
    required this.animalCount,
    required this.lactatingCount,
    required this.initialStatus,
  });

  factory BlockApiModel.fromJson(Map<String, dynamic> json) {
    return BlockApiModel(
      id: json['id']?.toString() ?? '',
      blockName: json['block_name']?.toString() ?? '',
      blockType: json['block_type']?.toString() ?? 'General',
      capacity: _toInt(json['capacity']),
      animalCount: _toInt(json['animal_count']),
      lactatingCount: _toInt(json['lactating_count']),
      initialStatus: json['initial_status']?.toString() ?? 'available',
    );
  }

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }
}

/// ===============================
/// COW MODEL (Animals in Block)
/// ===============================
class CowData {
  final String id;
  final String tagNumber;
  final String breed;
  final String age;
  final String status;

  CowData({
    required this.id,
    required this.tagNumber,
    required this.breed,
    required this.age,
    required this.status,
  });

  factory CowData.fromApiJson(Map<String, dynamic> json) {
    return CowData(
      id: json['id'].toString(),
      tagNumber: json['tag_number']?.toString() ?? 'Unknown',
      breed: json['breed']?.toString() ?? 'Unknown',
      age: json['age']?.toString() ?? '0',
      status: json['status']?.toString() ?? 'Unknown',
    );
  }
}

/// ===============================
/// CREATE BLOCK MODEL
/// ===============================
class ExtendedBlock {
  final String name;
  final String? description;
  final String type;
  final int capacity;
  final String initialStatus;

  ExtendedBlock({
    required this.name,
    this.description,
    required this.type,
    required this.capacity,
    required this.initialStatus,
  });

  Map<String, dynamic> toApiJson() {
    return {
      'block_name': name,
      'description': description,
      'block_type': type,
      'capacity': capacity,
      'initial_status': initialStatus,
    };
  }
}

/// ===============================
/// BLOCK API SERVICE
/// ===============================
class BlockApiService {
  /// GET BLOCKS WITH STATS
  static Future<List<BlockApiModel>> getBlocksWithStats() async {
    final response = await ApiClient.get("/blocks/stats"); // ✅ CORRECT

    final list = response is List ? response : [];
    return list.whereType<Map<String, dynamic>>().map((e) => BlockApiModel.fromJson(e)).toList();
  }

  /// Paginated endpoint for the animals of a block (PaginatedListController);
  /// rows → CowData.fromApiJson.
  static String animalsInBlockEndpoint(String blockId) => "/blocks/$blockId/animals";

  /// GET ANIMALS IN BLOCK
  static Future<List<CowData>> getAnimalsInBlock(String blockId) async {
    final response = await ApiClient.get("/blocks/$blockId/animals"); // ✅

    final list = response is List ? response : [];
    return list.whereType<Map<String, dynamic>>().map((e) => CowData.fromApiJson(e)).toList();
  }

  /// CREATE BLOCK
  static Future<void> createBlock(ExtendedBlock block) async {
    await ApiClient.post(
      "/blocks", // ✅ CORRECT
      block.toApiJson(),
    );
  }
}
