import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/finance_service.dart';

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});
  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  Map<String, dynamic> _kpi = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FinanceService.getKpi();
    if (!mounted) return;
    setState(() { _kpi = r; _loading = false; });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final isDesktop = MediaQuery.of(context).size.width > 800;

    final features = [
      _Feature(Icons.receipt_long, 'Income & Expense Tracking',
          'Record all farm income and expenses with categories', const Color(0xFF166534), const Color(0xFFDCFCE7),
          '/finance/transactions', 'Record'),
      _Feature(Icons.analytics, 'Cost per Cow Dashboard',
          'Annual cost breakdown per cow vs industry benchmarks', const Color(0xFF0891B2), const Color(0xFFCFFAFE),
          '/finance/cost-per-cow', 'Analyse'),
      _Feature(Icons.local_atm, 'Milk Income Analyser',
          'Track pool prices, quality bonuses and levies', const Color(0xFFD97706), const Color(0xFFFEF3C7),
          '/finance/milk-income', 'Track'),
      _Feature(Icons.trending_up, 'Cash Flow Forecasting',
          '12-month forecast using your income/expense history', const Color(0xFF7C3AED), const Color(0xFFEDE9FE),
          '/finance/cash-flow', 'Forecast'),
      _Feature(Icons.dashboard_customize, 'Custom Reports & Dashboards',
          'KPI dashboard — copy report for bank, advisor, or accountant', const Color(0xFFDC2626), const Color(0xFFFEE2E2),
          '/finance/reports', 'Report'),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // Dark header with KPIs
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0xFF7C2D12), Color(0xFFB45309)],
                    ),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 6, offset: const Offset(0, 3))],
                  ),
                  padding: EdgeInsets.fromLTRB(hp, 16, hp, 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => context.pop(),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.account_balance_wallet, color: Colors.white, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Finance & Analytics',
                            style: TextStyle(fontSize: _rfs(19), fontWeight: FontWeight.w700, color: Colors.white)),
                        Text('Know your numbers — income, costs, profit',
                            style: TextStyle(fontSize: _rfs(12), color: const Color(0xFFFED7AA))),
                      ])),
                      IconButton(
                        icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                        onPressed: () { setState(() => _loading = true); _load(); },
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _loading
                        ? const Center(child: SizedBox(height: 36, width: 36,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
                        : _kpiStrip(),
                  ]),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(hp),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _infoBanner(),
                      const SizedBox(height: 20),
                      Text('FINANCIAL FEATURES',
                          style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                              color: const Color(0xFF64748B), letterSpacing: 0.5)),
                      const SizedBox(height: 12),
                      isDesktop ? _desktopGrid(features) : _mobileList(features),
                      const SizedBox(height: 24),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kpiStrip() {
    final month = (_kpi['this_month'] as Map?) ?? {};
    final income = _n(month['income']);
    final expense = _n(month['expense']);
    final net = _n(month['net']);
    return Row(children: [
      Expanded(child: _kpiChip('Income (Month)', income == 0 ? '—' : '₹${income.toInt()}', Icons.arrow_upward, const Color(0xFF4ADE80), 'this month')),
      const SizedBox(width: 8),
      Expanded(child: _kpiChip('Expenses (Month)', expense == 0 ? '—' : '₹${expense.toInt()}', Icons.arrow_downward, const Color(0xFFFCA5A5), 'this month')),
      const SizedBox(width: 8),
      Expanded(child: _kpiChip('Net Profit', net == 0 ? '—' : '₹${net.toInt()}', Icons.account_balance, net >= 0 ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5), 'this month')),
    ]);
  }

  Widget _kpiChip(String label, String value, IconData icon, Color color, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Column(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: Colors.white)),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(9), color: Colors.white70)),
      ]),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lightbulb_outline, color: Color(0xFFD97706), size: 18),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('How to use Finance & Analytics',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF92400E))),
          const SizedBox(height: 4),
          Text(
            '1. Record daily income (milk sales, calf sales) in Income & Expense\n'
            '2. Record all expenses (feed, vet, labour) regularly\n'
            '3. Check Cost per Cow monthly to benchmark your farm\n'
            '4. Use Custom Reports to generate a PDF-ready summary for your bank or accountant',
            style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF92400E), height: 1.6),
          ),
        ])),
      ]),
    );
  }

  Widget _mobileList(List<_Feature> features) {
    return Column(children: features.map((f) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _featureCard(f),
    )).toList());
  }

  Widget _desktopGrid(List<_Feature> features) {
    final rows = <Widget>[];
    for (int i = 0; i < features.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: _featureCard(features[i])),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < features.length ? _featureCard(features[i + 1]) : const SizedBox()),
        ]),
      ));
    }
    return Column(children: rows);
  }

  Widget _featureCard(_Feature f) {
    return InkWell(
      onTap: () => context.push(f.route),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(color: f.bgColor, borderRadius: BorderRadius.circular(12)),
            child: Icon(f.icon, color: f.color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(f.title,
                  style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B)))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: f.bgColor, borderRadius: BorderRadius.circular(20)),
                child: Text(f.tag, style: TextStyle(fontSize: _rfs(10), color: f.color, fontWeight: FontWeight.w600)),
              ),
            ]),
            const SizedBox(height: 3),
            Text(f.subtitle, style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF64748B), height: 1.4)),
          ])),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1), size: 18),
        ]),
      ),
    );
  }
}

class _Feature {
  final IconData icon;
  final String title, subtitle, route, tag;
  final Color color, bgColor;
  const _Feature(this.icon, this.title, this.subtitle, this.color, this.bgColor, this.route, this.tag);
}
