// ApiClient._handleResponse unwraps {success:true, data:X} → returns X directly.
// So r from ApiClient.get/post/put/delete is already the `data` value.
import 'package:flutter/material.dart';
import 'auth/api_client.dart';

class EquipmentService {
  // ── Equipment CRUD ──────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getEquipment() async {
    try {
      final r = await ApiClient.get('/equipment');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addEquipment(
      Map<String, dynamic> data) async {
    final r = await ApiClient.post('/equipment', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> updateEquipment(
      String id, Map<String, dynamic> data) async {
    await ApiClient.put('/equipment/$id', data);
  }

  static Future<void> deleteEquipment(String id) async {
    await ApiClient.delete('/equipment/$id');
  }

  static Future<List<Map<String, dynamic>>> getOverdueEquipment() async {
    try {
      final r = await ApiClient.get('/equipment/overdue');
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  /// Paginated list endpoint for PaginatedListController (sorted by name).
  static const String equipmentEndpoint = '/equipment';

  // ── Maintenance Logs ────────────────────────────────────────────────────────

  /// Paginated maintenance-log endpoint (newest first) for
  /// PaginatedListController: one equipment's logs, or all logs.
  static String maintenanceLogsEndpoint({String? equipmentId}) =>
      equipmentId != null ? '/equipment/$equipmentId/maintenance' : '/maintenance';

  /// If [equipmentId] is provided, returns logs for that equipment only.
  /// Otherwise returns all maintenance logs across all equipment.
  static Future<List<Map<String, dynamic>>> getMaintenanceLogs(
      {String? equipmentId}) async {
    try {
      final endpoint = equipmentId != null
          ? '/equipment/$equipmentId/maintenance'
          : '/maintenance';
      final r = await ApiClient.get(endpoint);
      return (r as List? ?? []).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>> addMaintenanceLog(
      String equipmentId, Map<String, dynamic> data) async {
    final r =
        await ApiClient.post('/equipment/$equipmentId/maintenance', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteMaintenanceLog(String id) async {
    await ApiClient.delete('/maintenance/$id');
  }

  // ── Label & Color Helpers ───────────────────────────────────────────────────

  static String statusLabel(String s) {
    switch (s) {
      case 'operational':
        return 'Operational';
      case 'needs_service':
        return 'Needs Service';
      case 'out_of_service':
        return 'Out of Service';
      case 'scheduled':
        return 'Scheduled';
      default:
        return s;
    }
  }

  static Color statusColor(String s) {
    switch (s) {
      case 'operational':
        return const Color(0xFF22C55E);
      case 'needs_service':
        return const Color(0xFFF59E0B);
      case 'out_of_service':
        return const Color(0xFFEF4444);
      case 'scheduled':
        return const Color(0xFF3B82F6);
      default:
        return const Color(0xFF6B7280);
    }
  }

  static String typeLabel(String t) {
    switch (t) {
      case 'milking_machine':
        return 'Milking Machine';
      case 'tractor':
        return 'Tractor';
      case 'pump':
        return 'Pump';
      case 'generator':
        return 'Generator';
      case 'other':
        return 'Other';
      default:
        return t;
    }
  }

  static String maintenanceTypeLabel(String t) {
    switch (t) {
      case 'routine':
        return 'Routine';
      case 'repair':
        return 'Repair';
      case 'emergency':
        return 'Emergency';
      case 'inspection':
        return 'Inspection';
      default:
        return t;
    }
  }
}
