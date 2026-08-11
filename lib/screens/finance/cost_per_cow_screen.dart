import 'package:flutter/material.dart';
import '../../services/finance_service.dart';

class CostPerCowScreen extends StatefulWidget {
  const CostPerCowScreen({super.key});
  @override
  State<CostPerCowScreen> createState() => _CostPerCowScreenState();
}

class _CostPerCowScreenState extends State<CostPerCowScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _months = 12;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FinanceService.getCostPerCow(months: _months);
    if (!mounted) return;
    setState(() { _data = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final breakdown = (_data['category_breakdown'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final benchmarks = (_data['benchmarks'] as Map?) ?? {};

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)), onPressed: () => Navigator.pop(context)),
        title: Text('Cost per Cow', style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _months,
            underline: const SizedBox(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
            items: [3, 6, 12].map((m) => DropdownMenuItem(value: m, child: Text('${m}mo'))).toList(),
            onChanged: (v) { setState(() => _months = v!); _load(); },
          ),
          const SizedBox(width: 4),
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF0891B2)), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF0891B2)))
          : SingleChildScrollView(
              padding: EdgeInsets.all(hp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _infoBanner(),
                const SizedBox(height: 20),
                _kpiRow(),
                const SizedBox(height: 20),
                if (breakdown.isEmpty)
                  _noDataCard()
                else ...[
                  Text('EXPENSE BREAKDOWN VS BENCHMARKS',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  ...breakdown.map((cat) => _categoryBar(cat, benchmarks)),
                  const SizedBox(height: 20),
                  _benchmarkCard(),
                ],
              ]),
            ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF3B82F6), size: 16),
          const SizedBox(width: 8),
          Text('How this is calculated',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF1E40AF))),
        ]),
        const SizedBox(height: 8),
        Text(
          'Cost per Cow = Total Expenses ÷ Number of Active Cows for the selected period.\n\n'
          'The bars below show your actual spending by category compared to industry benchmarks. '
          'If a bar is red, you\'re spending more than the typical farm in that category.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF1E40AF), height: 1.5),
        ),
      ]),
    );
  }

  Widget _kpiRow() {
    final cowCount = _n(_data['cow_count']);
    final costPerCow = _n(_data['cost_per_cow']);
    final costPerLitre = _n(_data['cost_per_litre']);
    final totalExpense = _n(_data['total_expense']);
    return Column(children: [
      Row(children: [
        Expanded(child: _kpiCard('Total Expenses', '₹${totalExpense.toInt()}', Icons.receipt_long, const Color(0xFFDC2626))),
        const SizedBox(width: 8),
        Expanded(child: _kpiCard('Active Cows', '${cowCount.toInt()}', Icons.pets, const Color(0xFF0891B2))),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: _kpiCard('Cost per Cow', costPerCow == 0 ? '—' : '₹${costPerCow.toInt()}', Icons.person, const Color(0xFF166534))),
        const SizedBox(width: 8),
        Expanded(child: _kpiCard('Cost per Litre', costPerLitre == 0 ? '—' : '₹${costPerLitre.toStringAsFixed(2)}', Icons.water_drop, const Color(0xFFD97706))),
      ]),
    ]);
  }

  Widget _kpiCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
          Text(label, style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF64748B))),
        ]),
      ]),
    );
  }

  Widget _categoryBar(Map<String, dynamic> cat, Map benchmarks) {
    final label = FinanceService.categoryLabel(cat['category'] ?? '');
    final total = _n(cat['total']);
    final pct = _n(cat['pct']);
    final totalExpense = _n(_data['total_expense']);
    final maxAmount = totalExpense > 0 ? totalExpense : 1.0;
    final barWidth = (total / maxAmount).clamp(0.0, 1.0);

    // Find benchmark
    final bench = benchmarks[cat['category']] as Map?;
    final targetPct = bench != null ? _n(bench['target_pct']) : 0.0;
    final isOver = targetPct > 0 && pct > targetPct + 5;
    final barColor = isOver ? const Color(0xFFDC2626) : const Color(0xFF0891B2);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isOver ? const Color(0xFFDC2626).withValues(alpha: 0.3) : const Color(0xFFE2E8F0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)))),
          if (targetPct > 0) ...[
            Text('Target: ${targetPct.toInt()}%  ',
                style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF94A3B8))),
          ],
          Text('₹${total.toInt()}', style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: barColor)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: barColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
            child: Text('${pct.toStringAsFixed(1)}%', style: TextStyle(fontSize: 11, color: barColor, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: barWidth,
            minHeight: 8,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: AlwaysStoppedAnimation(barColor),
          ),
        ),
        if (isOver)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              const Icon(Icons.warning_amber_outlined, size: 13, color: Color(0xFFDC2626)),
              const SizedBox(width: 4),
              Text('Above benchmark (${targetPct.toInt()}% typical)',
                  style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626))),
            ]),
          ),
      ]),
    );
  }

  Widget _benchmarkCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBBF7D0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.bar_chart, color: Color(0xFF166534), size: 16),
          const SizedBox(width: 8),
          Text('Industry Benchmarks', style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF166534))),
        ]),
        const SizedBox(height: 8),
        Text(
          'Feed: ~55%  •  Labour: ~18%  •  Vet & Medicine: ~7%\n'
          'Contractors: ~8%  •  Fuel: ~5%  •  Other: ~7%',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF166534), height: 1.5),
        ),
        const SizedBox(height: 6),
        Text('Source: Average Indian dairy farm cost structure.',
            style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF64748B))),
      ]),
    );
  }

  Widget _noDataCard() {
    return Container(
      padding: const EdgeInsets.all(28), alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        const Icon(Icons.bar_chart_outlined, size: 40, color: Color(0xFF94A3B8)),
        const SizedBox(height: 12),
        Text('No expenses recorded yet', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600, color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text('Add expense transactions in Income & Expense Tracking. Once recorded, your cost breakdown will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5)),
      ]),
    );
  }
}
