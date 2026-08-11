import 'auth/api_client.dart';

class FinanceService {
  // ── TRANSACTIONS ──────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getTransactions({int days = 30, String? type, String? category}) async {
    try {
      String q = '?days=$days';
      if (type != null && type.isNotEmpty) q += '&type=$type';
      if (category != null && category.isNotEmpty) q += '&category=$category';
      final r = await ApiClient.get('/finance/transactions$q');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  static Future<Map<String, dynamic>> addTransaction(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/finance/transactions', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteTransaction(String id) async {
    await ApiClient.delete('/finance/transactions/$id');
  }

  // ── SUMMARY / P&L ─────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getSummary({int months = 6}) async {
    try {
      final r = await ApiClient.get('/finance/summary?months=$months');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── COST PER COW ──────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getCostPerCow({int months = 12}) async {
    try {
      final r = await ApiClient.get('/finance/cost-per-cow?months=$months');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── MILK INCOME ───────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getMilkIncome({int days = 90}) async {
    try {
      final r = await ApiClient.get('/finance/milk-income?days=$days');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  static Future<Map<String, dynamic>> addMilkIncome(Map<String, dynamic> data) async {
    final r = await ApiClient.post('/finance/milk-income', data);
    return r is Map<String, dynamic> ? r : {};
  }

  static Future<void> deleteMilkIncome(String id) async {
    await ApiClient.delete('/finance/milk-income/$id');
  }

  // ── CASH FLOW ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getCashFlow({int months = 12}) async {
    try {
      final r = await ApiClient.get('/finance/cash-flow?months=$months');
      if (r is Map<String, dynamic>) {
        // backend wraps response in {success, data:{...}} — unwrap
        if (r['data'] is Map<String, dynamic>) return r['data'] as Map<String, dynamic>;
        return r;
      }
      return {};
    } catch (_) { return {}; }
  }

  // ── KPI ───────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getKpi() async {
    try {
      final r = await ApiClient.get('/finance/kpi');
      return r is Map<String, dynamic> ? r : {};
    } catch (_) { return {}; }
  }

  // ── CUSTOM REPORTS ────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getCustomReport({int months = 3}) async {
    try {
      final r = await ApiClient.get('/finance/custom-report?months=$months');
      if (r is Map<String, dynamic>) {
        if (r['data'] is Map<String, dynamic>) return r['data'] as Map<String, dynamic>;
        return r;
      }
      return {};
    } catch (_) { return {}; }
  }

  // ── HELPERS ───────────────────────────────────────────────────────────
  static const incomeCategories = [
    'milk_sales', 'cull_cow', 'calf_sale', 'government_subsidy', 'other_income',
  ];

  static const expenseCategories = [
    'feed', 'vet_medicine', 'labour', 'fuel', 'contractors',
    'maintenance', 'insurance', 'utilities', 'other_expense',
  ];

  static String categoryLabel(String cat) {
    const map = {
      'milk_sales': 'Milk Sales',
      'cull_cow': 'Cull Cow Sale',
      'calf_sale': 'Calf Sale',
      'government_subsidy': 'Govt Subsidy',
      'other_income': 'Other Income',
      'feed': 'Feed & Fodder',
      'vet_medicine': 'Vet & Medicine',
      'labour': 'Labour',
      'fuel': 'Fuel',
      'contractors': 'Contractors',
      'maintenance': 'Maintenance',
      'insurance': 'Insurance',
      'utilities': 'Utilities',
      'other_expense': 'Other Expense',
    };
    return map[cat] ?? cat;
  }
}
