import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

class InventoryReportService {

  /// FETCH INVENTORY REPORT
  static Future<Map<String, dynamic>> fetchInventoryReport(String filter) async {

    final response = await http.get(
      Uri.parse("${ApiConstants.baseUrl}/reports/inventory?filter=$filter"),
    );

    if (response.statusCode == 200) {

      final data = jsonDecode(response.body);

      return data;

    } else {
      throw Exception("Failed to load inventory report");
    }
  }

  /// FETCH FARM SETTINGS
  static Future<String> fetchFarmName() async {

    final response = await http.get(
      Uri.parse("${ApiConstants.baseUrl}/farm-settings"),
    );

    if (response.statusCode == 200) {

      final data = jsonDecode(response.body);

      return data['data']['farm_name'] ?? "Farm Report";

    } else {
      return "Farm Report";
    }
  }
}