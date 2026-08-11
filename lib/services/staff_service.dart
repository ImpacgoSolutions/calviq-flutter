import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/staff_member.dart';
import '../utils/constants.dart';

class StaffService {

  /// ==============================
  /// FETCH STAFF MEMBERS
  /// ==============================
  static Future<List<StaffMember>> fetchStaff() async {

    final response = await http.get(
      Uri.parse("${ApiConstants.baseUrl}/staff"),
      headers: {
        'Content-Type': 'application/json',
      },
    );

    if (response.statusCode == 200) {

      final List data = jsonDecode(response.body);

      return data
          .map((e) => StaffMember.fromJson(e))
          .toList();

    } else {

      throw Exception("Failed to load staff");

    }
  }
}