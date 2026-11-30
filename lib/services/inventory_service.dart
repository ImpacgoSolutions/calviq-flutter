// // lib/services/inventory_service.dart

// import 'dart:convert';
// import 'package:CFMS/services/auth/auth_service.dart';
// import 'package:http/http.dart' as http;
// import '../models/inventory_models.dart';
// import '../utils/constants.dart';

// class InventoryService {

//   /// =============================
//   /// GET HEADERS WITH AUTH TOKEN
//   /// =============================
//   static Future<Map<String, String>> _getHeaders() async {
//     final token = await AuthService.getAuthToken();

//     return {
//       'Content-Type': 'application/json',
//       if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
//     };
//   }

//   /// =============================
//   /// HANDLE UNAUTHORIZED RESPONSE
//   /// =============================
//   static Future<void> _handleUnauthorized(http.Response response) async {
//     if (response.statusCode == 401) {
//       // Token expired or invalid
//       await AuthService.logout();
//       throw Exception('Session expired. Please login again.');
//     }
//   }

//   /// =============================
//   /// SAFE DOUBLE PARSER
//   /// =============================
//   static double _parseDouble(dynamic value) {
//     if (value == null) return 0.0;
//     if (value is num) return value.toDouble();
//     if (value is String) return double.tryParse(value) ?? 0.0;
//     return 0.0;
//   }

//   /// =============================
//   /// FETCH INVENTORY ITEMS
//   /// =============================
//   static Future<List<InventoryItem>> fetchInventory() async {
//     final headers = await _getHeaders();

//     final response = await http.get(
//       Uri.parse("${ApiConstants.baseUrl}/inventory"),
//       headers: headers,
//     );

//     await _handleUnauthorized(response);

//     if (response.statusCode != 200) {
//       throw Exception("Failed to load inventory");
//     }

//     final List<dynamic> data = jsonDecode(response.body);

//     List<InventoryItem> items = [];

//     for (var itemData in data) {
//       final transactions = await fetchItemTransactions(itemData['id'].toString());

//       items.add(
//         InventoryItem(
//           id: itemData['id'].toString(),
//           name: itemData['name'] ?? '',
//           category: itemData['category'] ?? 'Other',
//           currentStock: _parseDouble(itemData['current_stock']),
//           unit: itemData['unit'] ?? 'units',
//           minThreshold: _parseDouble(itemData['min_threshold']),
//           openingBalance: _parseDouble(itemData['opening_balance']),
//           lastUpdated: itemData['last_updated'] != null
//               ? DateTime.parse(itemData['last_updated'])
//               : DateTime.now(),
//           transactions: transactions,
//         ),
//       );
//     }

//     return items;
//   }

//   /// =============================
//   /// FETCH ITEM TRANSACTIONS
//   /// =============================
//   static Future<List<Transaction>> fetchItemTransactions(String itemId) async {
//     try {
//       final headers = await _getHeaders();

//       final response = await http.get(
//         Uri.parse("${ApiConstants.baseUrl}/inventory/$itemId/transactions"),
//         headers: headers,
//       );

//       await _handleUnauthorized(response);

//       if (response.statusCode == 200) {
//         final List<dynamic> data = jsonDecode(response.body);
//         return data.map((t) {
//           return Transaction(
//             t['transaction_date'] != null
//                 ? DateTime.parse(t['transaction_date'])
//                 : DateTime.now(),
//             t['transaction_type'] ?? 'In',
//             _parseDouble(t['quantity']),
//             t['reason'] ?? 'No reason provided',
//           );
//         }).toList();
//       }
//     } catch (e) {
//       print('Error fetching transactions: $e');
//     }
//     return [];
//   }

//   /// =============================
//   /// ADD NEW ITEM
//   /// =============================
//   static Future<InventoryItem> addItem(Map<String, dynamic> data) async {
//     final headers = await _getHeaders();

//     final response = await http.post(
//       Uri.parse("${ApiConstants.baseUrl}/inventory"),
//       headers: headers,
//       body: jsonEncode(data),
//     );

//     await _handleUnauthorized(response);

//     if (response.statusCode != 201) {
//       throw Exception("Failed to add item");
//     }

//     final json = jsonDecode(response.body);

//     return InventoryItem(
//       id: json['id'].toString(),
//       name: json['name'],
//       category: json['category'],
//       currentStock: _parseDouble(json['current_stock']),
//       unit: json['unit'],
//       minThreshold: _parseDouble(json['min_threshold']),
//       openingBalance: _parseDouble(json['opening_balance']),
//       lastUpdated: DateTime.now(),
//       transactions: [],
//     );
//   }

//   /// =============================
//   /// ADD TRANSACTION
//   /// =============================
//   static Future<void> addTransaction(
//     String id,
//     Map<String, dynamic> data,
//   ) async {
//     final headers = await _getHeaders();

//     final response = await http.post(
//       Uri.parse("${ApiConstants.baseUrl}/inventory/$id/transaction"),
//       headers: headers,
//       body: jsonEncode(data),
//     );

//     await _handleUnauthorized(response);

//     if (response.statusCode != 200) {
//       throw Exception("Failed to add transaction");
//     }
//   }

//   /// =============================
//   /// UPDATE INVENTORY ITEM
//   /// =============================
//   static Future<void> updateItem(
//     String id,
//     Map<String, dynamic> data,
//   ) async {
//     final headers = await _getHeaders();

//     final response = await http.put(
//       Uri.parse("${ApiConstants.baseUrl}/inventory/$id"),
//       headers: headers,
//       body: jsonEncode(data),
//     );

//     await _handleUnauthorized(response);

//     if (response.statusCode != 200) {
//       throw Exception("Failed to update item");
//     }
//   }

//   /// =============================
//   /// DELETE ITEM
//   /// =============================
//   static Future<void> deleteItem(String id) async {
//     final headers = await _getHeaders();

//     final response = await http.delete(
//       Uri.parse("${ApiConstants.baseUrl}/inventory/$id"),
//       headers: headers,
//     );

//     await _handleUnauthorized(response);

//     if (response.statusCode != 200) {
//       throw Exception("Failed to delete item");
//     }
//   }
// }
import '../models/inventory_models.dart';
import 'auth/api_client.dart';

class InventoryService {
  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static Future<List<InventoryItem>> fetchInventory() async {
    try {
      final response = await ApiClient.get('/inventory');
      final List raw = response is List
          ? response
          : (response is Map ? (response['data'] as List? ?? response['items'] as List? ?? []) : []);
      return raw
          .whereType<Map<String, dynamic>>()
          .map((json) => InventoryItem.fromJson(json))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<InventoryItem?> addItem(Map<String, dynamic> data) async {
    try {
      final response = await ApiClient.post('/inventory', data);
      if (response is Map<String, dynamic>) return InventoryItem.fromJson(response);
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<InventoryItem?> updateItem(String id, Map<String, dynamic> data) async {
    try {
      final response = await ApiClient.put('/inventory/$id', data);
      if (response is Map<String, dynamic>) return InventoryItem.fromJson(response);
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> deleteItem(String id) async {
    await ApiClient.delete('/inventory/$id');
  }

  static Future<double?> addTransaction(String itemId, Map<String, dynamic> data) async {
    try {
      final r = await ApiClient.post('/inventory/$itemId/transaction', data);
      if (r is Map) return _toDouble(r['newStock']);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Maps one row of GET /inventory/:id/transactions to a [Transaction].
  static Transaction transactionFromJson(Map<String, dynamic> t) {
    return Transaction(
      t['transaction_date'] != null
          ? DateTime.tryParse(t['transaction_date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      t['transaction_type']?.toString() ?? 'In',
      _toDouble(t['quantity']),
      t['reason']?.toString() ?? '',
    );
  }

  /// Newest-first transactions of one item. Pass [limit] to fetch only the
  /// most recent rows (server paging: `?limit=N`, first page only); without
  /// it the full history is downloaded. For a scrollable history use
  /// PaginatedListController(endpoint: '/inventory/$itemId/transactions').
  static Future<List<Transaction>> loadTransactions(String itemId, {int? limit}) async {
    try {
      final endpoint = limit != null
          ? '/inventory/$itemId/transactions?limit=$limit'
          : '/inventory/$itemId/transactions';
      final response = await ApiClient.get(endpoint);
      final List raw = response is List
          ? response
          : (response is Map && response['data'] is List ? response['data'] as List : const []);
      return raw
          .whereType<Map>()
          .map((t) => transactionFromJson(Map<String, dynamic>.from(t)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getTransactions(String itemId) async {
    try {
      final response = await ApiClient.get('/inventory/$itemId/transactions');
      if (response is List) return List<Map<String, dynamic>>.from(response);
      return [];
    } catch (_) {
      return [];
    }
  }
}
