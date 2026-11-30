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
      // The milk report sends summary / daily_data / forecast next to `data`
      // (per-cow rows, capped: detail_truncated + detail_limit), so read the
      // whole body — ApiClient.get would unwrap it to the `data` list only.
      final r = await ApiClient.getRaw(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── INVENTORY ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchInventoryReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/inventory?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── FEED ──────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchFeedReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/feed?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── FINANCE ───────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchFinanceReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/finance?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── REPRODUCTION ──────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchReproductionReport({
    String filter = 'month',
    String? startDate,
    String? endDate,
  }) async {
    try {
      String q = '/reports/reproduction?filter=$filter';
      if (filter == 'custom' && startDate != null && endDate != null) {
        q += '&startDate=$startDate&endDate=$endDate';
      }
      final r = await ApiClient.get(q);
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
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
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── COW BLOCK SUMMARY ─────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchCowBlockReport() async {
    try {
      final r = await ApiClient.get('/reports/cows/block-summary');
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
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
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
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
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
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
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── STAFF ─────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> fetchStaffReport() async {
    try {
      final r = await ApiClient.get('/reports/staff');
      return r is Map<String, dynamic> ? r : {};
    } catch (e) { throw Exception('Failed to fetch report: $e'); }
  }

  // ── LOCAL REPORT DEFINITIONS ──────────────────────────────────────────
  static List<ReportModel> getReports() => [
    ReportModel(title: 'Milk Production', subtitle: 'Production trends & forecast', size: '~2 min', icon: Icons.water_drop,                        color: const Color(0xFF3B82F6)),
    ReportModel(title: 'Inventory',       subtitle: 'Stock levels & alerts',        size: '~1 min', icon: Icons.inventory_2_outlined,              color: const Color(0xFFD97706)),
    ReportModel(title: 'Vaccinations',    subtitle: 'Schedule & compliance',        size: '~2 min', icon: Icons.vaccines,                          color: const Color(0xFF8B5CF6)),
    ReportModel(title: 'Health Issues',   subtitle: 'Incident analysis',            size: '~2 min', icon: Icons.health_and_safety,                 color: const Color(0xFFEF4444)),
    ReportModel(title: 'Treatments',      subtitle: 'Medication history',           size: '~2 min', icon: Icons.medication,                        color: const Color(0xFF059669)),
    ReportModel(title: 'Staff',           subtitle: 'Team directory',               size: '~1 min', icon: Icons.people,                            color: const Color(0xFF0891B2)),
    ReportModel(title: 'Animal Report',   subtitle: 'Herd composition',             size: '~2 min', icon: Icons.agriculture,                       color: const Color(0xFF16A34A)),
    ReportModel(title: 'Finance',         subtitle: 'Income, expenses & profit',    size: '~2 min', icon: Icons.account_balance_wallet,            color: const Color(0xFF059669)),
    ReportModel(title: 'Reproduction',    subtitle: 'AI, calvings & conception',    size: '~2 min', icon: Icons.favorite,                          color: const Color(0xFFEC4899)),
    ReportModel(title: 'Feed',            subtitle: 'Feed consumption & breakdown', size: '~1 min', icon: Icons.grass,                             color: const Color(0xFF65A30D)),
  ];
}
