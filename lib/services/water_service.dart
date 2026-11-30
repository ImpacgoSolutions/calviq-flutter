// ApiClient._handleResponse unwraps {success:true, data:X} → returns X directly.
// So r from ApiClient.get/post/delete is already the `data` value.
import 'package:flutter/material.dart';
import 'package:calviq/services/auth/api_client.dart';

class WaterService {
  static Future<List<Map<String, dynamic>>> getReadings({
    String? source,
    String? month,
  }) async {
    try {
      final params = <String>[];
      if (source != null && source.isNotEmpty) {
        params.add('source=${Uri.encodeComponent(source)}');
      }
      if (month != null && month.isNotEmpty) {
        params.add('month=${Uri.encodeComponent(month)}');
      }
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final r = await ApiClient.get('/water-readings$q');
      if (r is List) return List<Map<String, dynamic>>.from(r);
      return [];
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addReading(
      Map<String, dynamic> data) async {
    final r = await ApiClient.post('/water-readings', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteReading(String id) async {
    await ApiClient.delete('/water-readings/$id');
  }

  static String qualityLabel(String q) {
    switch (q) {
      case 'good':
        return 'Good';
      case 'acceptable':
        return 'Acceptable';
      case 'poor':
        return 'Poor';
      case 'untested':
        return 'Untested';
      default:
        return q;
    }
  }

  static Color qualityColor(String q) {
    switch (q) {
      case 'good':
        return const Color(0xFF22C55E);
      case 'acceptable':
        return const Color(0xFF84CC16);
      case 'poor':
        return const Color(0xFFEF4444);
      case 'untested':
      default:
        return const Color(0xFF6B7280);
    }
  }
}
