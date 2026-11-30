import 'package:flutter/material.dart';
import 'auth/api_client.dart';

class AttendanceService {
  static Future<Map<String, dynamic>> getAttendance({String? date}) async {
    try {
      final q = date != null ? '?date=$date' : '';
      final r = await ApiClient.get('/staff/attendance$q');
      // ApiClient extracts 'data' from {success:true, data:[...]} — r is the List
      return {'data': r is List ? r : [], 'date': date};
    } catch (_) {
      return {'data': [], 'date': date};
    }
  }

  static Future<void> markAttendance({
    required String staffId,
    required String staffName,
    required String date,
    required String status,
    String? notes,
  }) async {
    await ApiClient.post('/staff/attendance', {
      'staff_id': staffId,
      'staff_name': staffName,
      'attendance_date': date,
      'status': status,
      'notes': notes,
    });
  }

  static String statusLabel(String s) {
    switch (s) {
      case 'present':   return 'Present';
      case 'absent':    return 'Absent';
      case 'late':      return 'Late';
      case 'half_day':  return 'Half Day';
      default:          return 'Unknown';
    }
  }

  static Color statusColor(String s) {
    switch (s) {
      case 'present':  return const Color(0xFF16A34A);
      case 'absent':   return const Color(0xFFDC2626);
      case 'late':     return const Color(0xFFD97706);
      case 'half_day': return const Color(0xFF2563EB);
      default:         return const Color(0xFF64748B);
    }
  }

  static Color statusBg(String s) {
    switch (s) {
      case 'present':  return const Color(0xFFDCFCE7);
      case 'absent':   return const Color(0xFFFEE2E2);
      case 'late':     return const Color(0xFFFEF3C7);
      case 'half_day': return const Color(0xFFDBEAFE);
      default:         return const Color(0xFFF1F5F9);
    }
  }
}
