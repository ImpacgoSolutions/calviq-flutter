// import 'package:flutter/material.dart';

// class InventoryItem {
//   final String name;
//   final String category;
//   final String quantity;
//   final String status;
//   final Color color;

//   InventoryItem({
//     required this.name,
//     required this.category,
//     required this.quantity,
//     required this.status,
//     required this.color,
//   });

//   factory InventoryItem.fromMap(Map<String, dynamic> data) {

//     final double qty = double.tryParse(data['quantity'].toString()) ?? 0;
//     final double min = double.tryParse(data['minStock'].toString()) ?? 0;

//     final bool isLow = qty < min;

//     return InventoryItem(
//       name: data['name'],
//       category: data['category'],
//       quantity: "${data['quantity']} ${data['unit']}",
//       status: isLow ? "Low" : "Normal",
//       color: isLow ? const Color(0xFFEF4444) : const Color(0xFF10B981),
//     );
//   }

//   get currentStock => null;

//   get minThreshold => null;

//   get id => null;

//   get unit => null;
// }

class InventoryItem {
  final String id;
  final String name;
  final double currentStock;
  final double minThreshold;
  final String unit;

  InventoryItem({
    required this.id,
    required this.name,
    required this.currentStock,
    required this.minThreshold,
    required this.unit,
  });

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      currentStock: _toDouble(json['current_stock']),
      minThreshold: _toDouble(json['min_threshold']),
      unit: json['unit']?.toString() ?? '',
    );
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}