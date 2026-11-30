import 'package:flutter/material.dart';
import 'auth/api_client.dart';

class CowSccService {
  static Future<List<Map<String, dynamic>>> getSccRecords({
    String? cowTag,
    String? month,
  }) async {
    try {
      final params = <String>[];
      if (cowTag != null && cowTag.isNotEmpty) {
        params.add('cow_tag=${Uri.encodeComponent(cowTag)}');
      }
      if (month != null && month.isNotEmpty) {
        params.add('month=${Uri.encodeComponent(month)}');
      }
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/cow-scc$q');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addSccRecord(
      Map<String, dynamic> data) async {
    final r = await ApiClient.post('/cow-scc', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteSccRecord(String id) async {
    await ApiClient.delete('/cow-scc/$id');
  }

  static Future<Map<String, dynamic>> estimateScc(String cowTag) async {
    final r = await ApiClient.get('/scc/estimate?cow_tag=${Uri.encodeComponent(cowTag)}');
    return r is Map<String, dynamic> ? r : {};
  }

  static String sccCategory(int sccValue) {
    if (sccValue < 100000) return 'Excellent';
    if (sccValue < 200000) return 'Good';
    if (sccValue < 400000) return 'Fair';
    if (sccValue < 800000) return 'High';
    return 'Critical';
  }

  static Color sccColor(int sccValue) {
    if (sccValue < 100000) return const Color(0xFF22C55E);
    if (sccValue < 200000) return const Color(0xFF84CC16);
    if (sccValue < 400000) return const Color(0xFFF59E0B);
    if (sccValue < 800000) return const Color(0xFFEF4444);
    return const Color(0xFF7C3AED);
  }
}
