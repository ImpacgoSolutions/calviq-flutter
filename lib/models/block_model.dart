//lib/ models/block_model.dart

/// ===============================
/// BASIC BLOCK MODEL (used in dropdowns etc.)
/// ===============================
class Block {
  final String id;
  final String name;
  final int animalCount;
  final int capacity;

  Block({
    required this.id,
    required this.name,
    required this.animalCount,
    required this.capacity,
  });

  factory Block.fromJson(Map<String, dynamic> json) {
    return Block(
      id: json['id']?.toString() ?? '',
      name: json['block_name']?.toString() ?? '',
      animalCount: _toInt(json['animal_count']),
      capacity: _toInt(json['capacity']),
    );
  }

  /// 🔒 SAFETY: Handles int / String / null from Postgres
  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }
}

/// ===============================
/// BLOCK WITH STATS MODEL (Farm Blocks screen)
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

  /// 🔒 SAFETY: Handles int / String / null from Postgres
  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }
}