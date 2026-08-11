import 'package:flutter/material.dart';
import '../models/report_model.dart';
import 'auth/api_client.dart';

class ReportService {
  // ── MILK ──────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchMilkReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/milk?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── INVENTORY ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchInventoryReport() async {
    try {
      final r = await ApiClient.get('/reports/inventory');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── ANIMALS / HERD ────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchAnimalReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/animals?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── COW BLOCK SUMMARY ─────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchCowBlockReport() async {
    try {
      final r = await ApiClient.get('/reports/cows/block-summary');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── VACCINATIONS ──────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchVaccinationReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/vaccinations?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── HEALTH ISSUES ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchHealthReport({
    String filter = 'month',
    String? priority,
    String? issueType,
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/health?filter=$filter';
      if (priority != null && priority != 'All') q += '&priority=$priority';
      if (issueType != null && issueType != 'All') q += '&issueType=$issueType';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── TREATMENTS ────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchTreatmentReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/treatments?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── STAFF ─────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchStaffReport() async {
    try {
      final r = await ApiClient.get('/reports/staff');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── LOCAL REPORT DEFINITIONS ──────────────────────────────────────────
  static List<ReportModel> getReports() => [
    ReportModel(title: 'Milk Production', subtitle: 'Production trends & forecast', size: '~2 min', icon: Icons.water_drop,           color: const Color(0xFF3B82F6)),
    ReportModel(title: 'Inventory',       subtitle: 'Stock levels & alerts',        size: '~1 min', icon: Icons.inventory_2_outlined, color: const Color(0xFFD97706)),
    ReportModel(title: 'Vaccinations',    subtitle: 'Schedule & compliance',        size: '~2 min', icon: Icons.vaccines,             color: const Color(0xFF8B5CF6)),
    ReportModel(title: 'Health Issues',   subtitle: 'Incident analysis',            size: '~2 min', icon: Icons.health_and_safety,    color: const Color(0xFFEF4444)),
    ReportModel(title: 'Treatments',      subtitle: 'Medication history',           size: '~2 min', icon: Icons.medication,           color: const Color(0xFF059669)),
    ReportModel(title: 'Staff',           subtitle: 'Team directory',               size: '~1 min', icon: Icons.people,               color: const Color(0xFF0891B2)),
    ReportModel(title: 'Animal Report',   subtitle: 'Herd composition',             size: '~2 min', icon: Icons.agriculture,          color: const Color(0xFF16A34A)),
  ];
}
