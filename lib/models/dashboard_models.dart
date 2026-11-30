class FarmSettings {
  final String farmName;
 
  FarmSettings({required this.farmName});
 
  factory FarmSettings.fromJson(Map<String, dynamic> json) {
    return FarmSettings(
      farmName: json['farm_name']?.toString() ??
          json['data']?['farm_name']?.toString() ??
          "CFMS",
    );
  }
}
 
class DashboardSummary {
  final int totalCows;
  final double totalMilk;
  final int sickCount;
  final int lactatingCount;
  final int pregnantCount;
  final int dryCount;
  final int calvesCount;
  final double todayMilk;

  DashboardSummary({
    required this.totalCows,
    required this.totalMilk,
    this.sickCount = 0,
    this.lactatingCount = 0,
    this.pregnantCount = 0,
    this.dryCount = 0,
    this.calvesCount = 0,
    this.todayMilk = 0.0,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      totalCows: _toInt(json['total_cows']),
      totalMilk: _toDouble(json['total_milk']),
      sickCount: _toInt(json['sick_count'] ?? json['sick']),
      lactatingCount: _toInt(json['lactating_count'] ?? json['lactating']),
      pregnantCount: _toInt(json['pregnant_count'] ?? json['pregnant']),
      dryCount: _toInt(json['dry_count'] ?? json['dry']),
      calvesCount: _toInt(json['calves_count'] ?? json['total_calves']),
      todayMilk: _toDouble(json['today_milk'] ?? json['today_total']),
    );
  }
 
  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }
 
  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}
 
class BlockStats {
  final String id;
  final String blockName;
  final String blockType;
  final int capacity;
  final int animalCount;
  final int lactatingCount;
  final String initialStatus;
 
  BlockStats({
    required this.id,
    required this.blockName,
    required this.blockType,
    required this.capacity,
    required this.animalCount,
    required this.lactatingCount,
    required this.initialStatus,
  });
 
  factory BlockStats.fromJson(Map<String, dynamic> json) {
    return BlockStats(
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
 
class Cow {
  final String id;
  final String tagNumber;
  final String breed;
  final String age;
  final String status;
 
  Cow({
    required this.id,
    required this.tagNumber,
    required this.breed,
    required this.age,
    required this.status,
  });
 
  factory Cow.fromJson(Map<String, dynamic> json) {
    return Cow(
      id: json['id']?.toString() ?? '',
      tagNumber: json['tag_number']?.toString() ?? 'Unknown',
      breed: json['breed']?.toString() ?? 'Unknown',
      age: json['age']?.toString() ?? '0',
      status: json['status']?.toString() ?? 'Unknown',
    );
  }
}
 
class NotificationData {
  final String id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final DateTime createdAt;
 
  final String? blockId;
  final String? itemId;
  final String? vaccinationId;
  final String? issueId;
  final String? cowTag;
 
  NotificationData({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.blockId,
    this.itemId,
    this.vaccinationId,
    this.issueId,
    this.cowTag,
  });
 
  factory NotificationData.fromJson(Map<String, dynamic> json) {
    return NotificationData(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      blockId: json['block_id']?.toString(),
      itemId: json['item_id']?.toString(),
      vaccinationId: json['vaccination_id']?.toString(),
      issueId: json['issue_id']?.toString(),
      cowTag: json['cow_tag']?.toString(),
    );
  }
}
 