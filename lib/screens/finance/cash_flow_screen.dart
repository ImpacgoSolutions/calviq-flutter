import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';

class CashFlowScreen extends StatefulWidget {
  const CashFlowScreen({super.key});
  @override
  State<CashFlowScreen> createState() => _CashFlowScreenState();
}

class _CashFlowScreenState extends State<CashFlowScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FinanceService.getCashFlow();
    if (!mounted) return;
    setState(() { _data = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final actual = (_data['actual'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final forecast = (_data['forecast'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final allMonths = [...actual, ...forecast];

    final avgIncome  = _n(_data['avg_monthly_income']);
    final avgExpense = _n(_data['avg_monthly_expense']);
    final avgNet     = _n(_data['avg_monthly_net']);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)), onPressed: () => Navigator.pop(context)),
        title: Text('Cash Flow Forecast', style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF7C3AED)), onPressed: _load)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : SingleChildScrollView(
              padding: EdgeInsets.all(hp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _infoBanner(),
                const SizedBox(height: 16),
                _avgRow(avgIncome, avgExpense, avgNet),
                const SizedBox(height: 20),
                if (allMonths.isEmpty)
                  _emptyState()
                else ...[
                  Text('12-MONTH CASH FLOW (ACTUAL + FORECAST)',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  _legendRow(),
                  const SizedBox(height: 12),
                  _chartCard(allMonths),
                  const SizedBox(height: 20),
                  Text('MONTHLY BREAKDOWN',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  _monthTable(allMonths),
                ],
              ]),
            ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFC4B5FD))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF7C3AED), size: 16),
          const SizedBox(width: 8),
          Text('How the forecast works',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF4C1D95))),
        ]),
        const SizedBox(height: 8),
        Text(
          'Solid bars = actual income and expenses you have recorded.\n'
          'Striped bars = forecast based on your average from the last 3 months.\n\n'
          'The more income & expense entries you record, the more accurate the forecast becomes. '
          'Use this to plan ahead for large bills (feed stock, vet costs) and bank meetings.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF4C1D95), height: 1.5),
        ),
      ]),
    );
  }

  Widget _avgRow(double income, double expense, double net) {
    return Row(children: [
      Expanded(child: _avgCard('Avg Income/Month', income == 0 ? '—' : '₹${income.toInt()}', const Color(0xFF166534))),
      const SizedBox(width: 8),
      Expanded(child: _avgCard('Avg Expense/Month', expense == 0 ? '—' : '₹${expense.toInt()}', const Color(0xFFDC2626))),
      const SizedBox(width: 8),
      Expanded(child: _avgCard('Avg Net/Month', net == 0 ? '—' : '₹${net.toInt()}',
          net >= 0 ? const Color(0xFF0891B2) : const Color(0xFFDC2626))),
    ]);
  }

  Widget _avgCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: color)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(10), color: const Color(0xFF64748B))),
      ]),
    );
  }

  Widget _legendRow() {
    return Row(children: [
      _legendItem(const Color(0xFF166534), 'Income (actual)'),
      const SizedBox(width: 12),
      _legendItem(const Color(0xFFDC2626), 'Expense (actual)'),
      const SizedBox(width: 12),
      _legendItem(const Color(0xFF86EFAC), 'Income (forecast)'),
      const SizedBox(width: 12),
      _legendItem(const Color(0xFFFCA5A5), 'Expense (forecast)'),
    ]);
  }

  Widget _legendItem(Color color, String label) {
    return Row(children: [
      Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
    ]);
  }

  Widget _chartCard(List<Map<String, dynamic>> months) {
    if (months.isEmpty) return const SizedBox();
    final allAmounts = months.expand((m) => [_n(m['income']), _n(m['expense'])]);
    final maxVal = allAmounts.fold(0.0, (a, b) => a > b ? a : b);
    final chartMax = maxVal > 0 ? maxVal * 1.2 : 10000.0;

    return Container(
      height: 200,
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: months.map((m) {
          final isForecast = m['is_forecast'] == true;
          final income  = _n(m['income']);
          final expense = _n(m['expense']);
          final incomePct  = chartMax > 0 ? (income  / chartMax).clamp(0.02, 1.0) : 0.02;
          final expensePct = chartMax > 0 ? (expense / chartMax).clamp(0.02, 1.0) : 0.02;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Expanded(child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: incomePct.toDouble(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isForecast ? const Color(0xFF86EFAC) : const Color(0xFF166534),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                  )),
                  const SizedBox(width: 1),
                  Expanded(child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: expensePct.toDouble(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isForecast ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                  )),
                ]),
                const SizedBox(height: 4),
                Text(_shortMonth(m['month']),
                    style: TextStyle(fontSize: 8, color: isForecast ? const Color(0xFF94A3B8) : const Color(0xFF64748B))),
              ]),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _monthTable(List<Map<String, dynamic>> months) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Expanded(flex: 2, child: Text('Month', style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
            Expanded(child: Text('Income', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: const Color(0xFF166534)))),
            Expanded(child: Text('Expense', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: const Color(0xFFDC2626)))),
            Expanded(child: Text('Net', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: const Color(0xFF64748B)))),
          ]),
        ),
        const Divider(height: 1),
        ...months.asMap().entries.map((e) {
          final m = e.value;
          final isForecast = m['is_forecast'] == true;
          final income  = _n(m['income']);
          final expense = _n(m['expense']);
          final net     = _n(m['net']);
          final netColor = net >= 0 ? const Color(0xFF166534) : const Color(0xFFDC2626);
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(children: [
                Expanded(flex: 2, child: Row(children: [
                  Text(_longMonth(m['month']),
                      style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF1E293B))),
                  if (isForecast)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(4)),
                      child: const Text('est.', style: TextStyle(fontSize: 9, color: Color(0xFF7C3AED))),
                    ),
                ])),
                Expanded(child: Text('₹${income.toInt()}', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF166634)))),
                Expanded(child: Text('₹${expense.toInt()}', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: _rfs(13), color: const Color(0xFFDC2626)))),
                Expanded(child: Text('₹${net.toInt()}', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: netColor))),
              ]),
            ),
            if (e.key < months.length - 1) const Divider(height: 1, indent: 14),
          ]);
        }),
      ]),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(28), alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Container(width: 72, height: 72, decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(36)),
            child: const Icon(Icons.trending_up, size: 36, color: Color(0xFF7C3AED))),
        const SizedBox(height: 16),
        Text('No cash flow data yet', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text('Start recording income and expenses in the Income & Expense screen. '
            'Once you have at least 1 month of data, the forecast will be generated automatically.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5)),
      ]),
    );
  }

  String _shortMonth(dynamic m) {
    if (m == null) return '';
    try {
      final d = DateTime.parse('$m-01');
      return DateFormat('MMM').format(d);
    } catch (_) { return m.toString().substring(5); }
  }

  String _longMonth(dynamic m) {
    if (m == null) return '';
    try {
      final d = DateTime.parse('$m-01');
      return DateFormat('MMM yy').format(d);
    } catch (_) { return m.toString(); }
  }
}
