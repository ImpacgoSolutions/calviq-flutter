// // lib/screens/inventory_models.dart
// class InventoryItem {
//   final String id;
//   final String name;
//   final String category;
//   double currentStock;
//   final String unit;
//   final double minThreshold;
//   DateTime lastUpdated;
//   final double openingBalance;
//   final List<Transaction> transactions;

//   InventoryItem({
//     required this.id,
//     required this.name,
//     required this.category,
//     required this.currentStock,
//     required this.unit,
//     required this.minThreshold,
//     required this.lastUpdated,
//     required this.openingBalance,
//     required this.transactions,
//   });
// }

// class Transaction {
//   final DateTime date;
//   final String type; // 'In' or 'Out'
//   final double quantity;
//   final String reason;

//   Transaction(this.date, this.type, this.quantity, this.reason);
// }

class InventoryItem {
  final String id;
  final String name;
  final String category;
  final double openingBalance;
  final double currentStock;
  final double minThreshold;
  final String unit;
  final DateTime lastUpdated;
  final List<Transaction> transactions;
  final String? cowId;
  final String? cowTag;
  final double totalIn;
  final double totalOut;
  final double costPerUnit;

  InventoryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.openingBalance,
    required this.currentStock,
    required this.minThreshold,
    required this.unit,
    required this.lastUpdated,
    required this.transactions,
    this.cowId,
    this.cowTag,
    this.totalIn = 0.0,
    this.totalOut = 0.0,
    this.costPerUnit = 0.0,
  });

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Other',
      openingBalance: _toDouble(json['opening_balance']),
      currentStock: _toDouble(json['current_stock']),
      minThreshold: _toDouble(json['min_threshold']),
      unit: json['unit']?.toString() ?? 'units',
      lastUpdated: json['last_updated'] != null
          ? DateTime.tryParse(json['last_updated'].toString()) ?? DateTime.now()
          : DateTime.now(),
      transactions: [],
      cowId: json['cow_id']?.toString(),
      cowTag: json['cow_tag']?.toString(),
      totalIn: _toDouble(json['total_in']),
      totalOut: _toDouble(json['total_out']),
      costPerUnit: _toDouble(json['cost_per_unit']),
    );
  }

  InventoryItem copyWith({
    double? currentStock,
    double? totalIn,
    double? totalOut,
    double? costPerUnit,
    List<Transaction>? transactions,
    DateTime? lastUpdated,
    String? cowId,
    String? cowTag,
  }) => InventoryItem(
    id: id, name: name, category: category,
    openingBalance: openingBalance,
    currentStock: currentStock ?? this.currentStock,
    minThreshold: minThreshold, unit: unit,
    lastUpdated: lastUpdated ?? this.lastUpdated,
    transactions: transactions ?? this.transactions,
    cowId: cowId ?? this.cowId,
    cowTag: cowTag ?? this.cowTag,
    totalIn: totalIn ?? this.totalIn,
    totalOut: totalOut ?? this.totalOut,
    costPerUnit: costPerUnit ?? this.costPerUnit,
  );

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'category': category,
    'opening_balance': openingBalance,
    'current_stock': currentStock,
    'min_threshold': minThreshold,
    'unit': unit,
    'last_updated': lastUpdated.toIso8601String(),
    'cow_id': cowId,
    'cow_tag': cowTag,
    'total_in': totalIn,
    'total_out': totalOut,
    'cost_per_unit': costPerUnit,
  };
}

class Transaction {
  final DateTime date;
  final String type; // 'In' or 'Out'
  final double quantity;
  final String reason;

  Transaction(this.date, this.type, this.quantity, this.reason);
}
