import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../services/finance_service.dart';

class CustomReportsScreen extends StatefulWidget {
  const CustomReportsScreen({super.key});
  @override
  State<CustomReportsScreen> createState() => _CustomReportsScreenState();
}

class _CustomReportsScreenState extends State<CustomReportsScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _months = 3;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FinanceService.getCustomReport(months: _months);
    if (!mounted) return;
    setState(() { _data = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final kpis = (_data['kpis'] as Map?) ?? {};
    final vsPrev = (_data['vs_previous'] as Map?) ?? {};
    final hasData = _n(kpis['total_income']) > 0 || _n(kpis['total_expense']) > 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)), onPressed: () => Navigator.pop(context)),
        title: Text('Custom Reports', style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _months,
            underline: const SizedBox(),
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B), fontWeight: FontWeight.w600),
            items: [1, 3, 6, 12].map((m) => DropdownMenuItem(value: m, child: Text('${m}mo'))).toList(),
            onChanged: (v) { setState(() => _months = v!); _load(); },
          ),
          const SizedBox(width: 4),
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFFDC2626)), onPressed: _load),
          if (!_loading && hasData)
            IconButton(
              icon: const Icon(Icons.share, color: Color(0xFFDC2626)),
              tooltip: 'Copy report to clipboard',
              onPressed: () => _copyReport(kpis, vsPrev),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : SingleChildScrollView(
              padding: EdgeInsets.all(hp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _purposeBanner(),
                const SizedBox(height: 20),
                if (!hasData)
                  _noDataCard()
                else ...[
                  _headerCard(kpis),
                  const SizedBox(height: 20),
                  Text('KEY PERFORMANCE INDICATORS',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: const Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  _kpiGrid(kpis, vsPrev),
                  const SizedBox(height: 20),
                  _exportCard(kpis, vsPrev),
                ],
                const SizedBox(height: 20),
              ]),
            ),
    );
  }

  Widget _purposeBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFCA5A5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.dashboard_customize, color: Color(0xFFDC2626), size: 16),
          const SizedBox(width: 8),
          Text('What is this report?',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF7F1D1D))),
        ]),
        const SizedBox(height: 8),
        Text(
          'This dashboard pulls all your financial data together into one summary. '
          'Select the period (1 month, 3 months, 6 months, or 12 months) and tap the Share button to copy a formatted text report.\n\n'
          'Share with your bank manager, accountant, or financial advisor via WhatsApp or Email.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF7F1D1D), height: 1.5),
        ),
      ]),
    );
  }

  Widget _headerCard(Map kpis) {
    final income  = _n(kpis['total_income']);
    final expense = _n(kpis['total_expense']);
    final net     = _n(kpis['net_profit']);
    final margin  = _n(kpis['gross_margin_pct']);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF7C2D12), Color(0xFFB45309)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.summarize_outlined, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text('Financial Summary — Last $_months Month${_months > 1 ? 's' : ''}',
              style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: Colors.white)),
        ]),
        Text('Generated: ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
            style: const TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 8, children: [
          _headerStat('Total Income', '₹${income.toInt()}'),
          _headerStat('Total Expenses', '₹${expense.toInt()}'),
          _headerStat('Net Profit', '₹${net.toInt()}'),
          _headerStat('Gross Margin', '${margin.toStringAsFixed(1)}%'),
        ]),
      ]),
    );
  }

  Widget _headerStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: Colors.white)),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(10), color: Colors.white70)),
      ]),
    );
  }

  Widget _kpiGrid(Map kpis, Map vsPrev) {
    final isDesktop = MediaQuery.of(context).size.width > 800;
    final cards = [
      _KpiDef('Revenue per Cow', '₹${_n(kpis['revenue_per_cow']).toInt()}', Icons.person, const Color(0xFF166534),
          'Total income ÷ number of active cows'),
      _KpiDef('Cost per Cow', '₹${_n(kpis['cost_per_cow']).toInt()}', Icons.pets, const Color(0xFFDC2626),
          'Total expenses ÷ number of active cows'),
      _KpiDef('Net per Cow', '₹${_n(kpis['net_per_cow']).toInt()}', Icons.savings, const Color(0xFF0891B2),
          'Net profit ÷ number of active cows'),
      _KpiDef('Revenue per Litre', '₹${_n(kpis['revenue_per_litre']).toStringAsFixed(2)}', Icons.water_drop, const Color(0xFF166634),
          'Total income ÷ total litres produced'),
      _KpiDef('Cost per Litre', '₹${_n(kpis['cost_per_litre']).toStringAsFixed(2)}', Icons.trending_down, const Color(0xFFD97706),
          'Total expenses ÷ total litres produced'),
      _KpiDef('Gross Margin', '${_n(kpis['gross_margin_pct']).toStringAsFixed(1)}%', Icons.pie_chart, const Color(0xFF7C3AED),
          '(Income − Expenses) ÷ Income × 100'),
    ];

    if (isDesktop) {
      return GridView.count(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.6,
        children: cards.map((k) => _kpiCard(k)).toList(),
      );
    }
    return GridView.count(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.5,
      children: cards.map((k) => _kpiCard(k)).toList(),
    );
  }

  Widget _kpiCard(_KpiDef k) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(k.icon, color: k.color, size: 18),
        const SizedBox(height: 8),
        Text(k.value, style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 2),
        Text(k.label, style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF64748B))),
        const SizedBox(height: 2),
        Text(k.desc, style: TextStyle(fontSize: _rfs(9), color: const Color(0xFF94A3B8)), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }

  Widget _exportCard(Map kpis, Map vsPrev) {
    return Column(children: [
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _copyReport(kpis, vsPrev),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.copy),
          label: Text('Copy Report to Clipboard', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600)),
        ),
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFF0FDF4), borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(Icons.check_circle_outline, color: Color(0xFF166534), size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(
            'After copying: open WhatsApp → find your bank manager or accountant → paste the report and send.',
            style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF166534), height: 1.4),
          )),
        ]),
      ),
    ]);
  }

  Widget _noDataCard() {
    return Container(
      padding: const EdgeInsets.all(28), alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0))),
      child: Column(children: [
        Container(width: 72, height: 72, decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(36)),
            child: const Icon(Icons.dashboard_customize_outlined, size: 36, color: Color(0xFFDC2626))),
        const SizedBox(height: 16),
        Text('No financial data recorded yet', style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text(
          'To generate a report, first record your income and expenses in "Income & Expense Tracking". '
          'Even a few weeks of data will produce useful KPIs.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: _rfs(13), color: const Color(0xFF64748B), height: 1.5),
        ),
      ]),
    );
  }

  void _copyReport(Map kpis, Map vsPrev) {
    final buf = StringBuffer();
    buf.writeln('===== FARM FINANCIAL REPORT =====');
    buf.writeln('Period: Last $_months month${_months > 1 ? 's' : ''}');
    buf.writeln('Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}');
    buf.writeln();
    buf.writeln('INCOME & PROFIT SUMMARY');
    buf.writeln('Total Income:   ₹${_n(kpis['total_income']).toInt()}');
    buf.writeln('Total Expenses: ₹${_n(kpis['total_expense']).toInt()}');
    buf.writeln('Net Profit:     ₹${_n(kpis['net_profit']).toInt()}');
    buf.writeln('Gross Margin:   ${_n(kpis['gross_margin_pct']).toStringAsFixed(1)}%');
    buf.writeln();
    buf.writeln('PER COW METRICS');
    buf.writeln('Revenue per cow: ₹${_n(kpis['revenue_per_cow']).toInt()}');
    buf.writeln('Cost per cow:    ₹${_n(kpis['cost_per_cow']).toInt()}');
    buf.writeln('Net per cow:     ₹${_n(kpis['net_per_cow']).toInt()}');
    buf.writeln('Active cows:     ${_n(_data['cow_count']).toInt()}');
    buf.writeln();
    buf.writeln('PER LITRE METRICS');
    buf.writeln('Revenue/litre: ₹${_n(kpis['revenue_per_litre']).toStringAsFixed(2)}');
    buf.writeln('Cost/litre:    ₹${_n(kpis['cost_per_litre']).toStringAsFixed(2)}');
    buf.writeln('Total litres:  ${_n(_data['total_litres']).toStringAsFixed(0)}L');
    if (_n(kpis['milk_income']) > 0) {
      buf.writeln();
      buf.writeln('MILK INCOME');
      buf.writeln('Milk income:   ₹${_n(kpis['milk_income']).toInt()}');
      buf.writeln('Avg price/L:   ₹${_n(kpis['avg_milk_price']).toStringAsFixed(2)}');
    }
    if (vsPrev['income_change_pct'] != null) {
      buf.writeln();
      buf.writeln('VS PREVIOUS PERIOD');
      final ic = _n(vsPrev['income_change_pct']);
      final ec = _n(vsPrev['expense_change_pct']);
      buf.writeln('Income change:  ${ic >= 0 ? '+' : ''}${ic.toStringAsFixed(1)}%');
      buf.writeln('Expense change: ${ec >= 0 ? '+' : ''}${ec.toStringAsFixed(1)}%');
    }
    buf.writeln('=================================');

    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Report copied! Paste in WhatsApp or Email to share.'),
      backgroundColor: Color(0xFF166534),
      duration: Duration(seconds: 4),
    ));
  }
}

class _KpiDef {
  final String label, value, desc;
  final IconData icon;
  final Color color;
  const _KpiDef(this.label, this.value, this.icon, this.color, this.desc);
}
