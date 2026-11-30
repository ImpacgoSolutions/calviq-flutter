import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/milk_service.dart';
import '../../widgets/empty_state.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class YieldVsCostScreen extends StatefulWidget {
  const YieldVsCostScreen({super.key});
  @override
  State<YieldVsCostScreen> createState() => _YieldVsCostScreenState();
}

class _YieldVsCostScreenState extends State<YieldVsCostScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _rows = [];
  double _pricePerLiter = 35.0;
  double _feedCostPerDay = 120.0;
  int _days = 30;
  bool _showChart = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await MilkService.getYieldVsCost(days: _days);
    if (!mounted) return;
    setState(() {
      _rows          = List<Map<String, dynamic>>.from(data['rows'] ?? []);
      _pricePerLiter = double.tryParse(data['price_per_liter']?.toString() ?? '35') ?? 35.0;
      _feedCostPerDay= double.tryParse(data['feed_cost_per_cow_day']?.toString() ?? '120') ?? 120.0;
      _loading = false;
    });
  }

  double get _totalRevenue  => _rows.fold(0, (s, r) => s + (_toD(r['revenue'])));
  double get _totalFeedCost => _rows.fold(0, (s, r) => s + (_toD(r['feed_cost'])));
  double get _totalProfit   => _totalRevenue - _totalFeedCost;

  double _toD(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFF59E0B)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFFF59E0B),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _periodSelector(),
                  const SizedBox(height: 14),
                  _summaryRow(),
                  const SizedBox(height: 16),
                  _viewToggle(),
                  const SizedBox(height: 12),
                  if (_showChart) _chart(),
                  if (!_showChart) _table(),
                  const SizedBox(height: 60),
                ],
              ),
            )),
      ])),
    );
  }

  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('milk_yield_vs_cost'.tr(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('milk_yield_vs_cost_desc'.tr(), style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]))),
      const SizedBox(width: 44, height: 44),
    ]),
  );

  Widget _periodSelector() => Row(children: [
    Text('Period:', style: TextStyle(fontSize: 13, color: context.textPrimary)),
    const SizedBox(width: 8),
    ...[7, 30, 90].map((d) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () { setState(() => _days = d); _load(); },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: _days == d ? const Color(0xFFF59E0B) : context.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _days == d ? const Color(0xFFF59E0B) : context.borderColor),
          ),
          child: Text('${d}d', style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600,
            color: _days == d ? Colors.white : context.textSecondary,
          )),
        ),
      ),
    )),
  ]);

  Widget _summaryRow() => Row(children: [
    _sumCard('Revenue', _totalRevenue, const Color(0xFF15803D), Icons.trending_up),
    const SizedBox(width: 10),
    _sumCard('Feed Cost', _totalFeedCost, const Color(0xFFDC2626), Icons.grass),
    const SizedBox(width: 10),
    _sumCard('Profit', _totalProfit, _totalProfit >= 0 ? const Color(0xFF0891B2) : const Color(0xFFDC2626), Icons.account_balance_wallet_outlined),
  ]);

  Widget _sumCard(String label, double v, Color c, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(children: [
        Icon(icon, size: 16, color: c),
        const SizedBox(height: 4),
        Text('₹${_fmt(v.abs().toInt())}',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c)),
        Text(label, style: TextStyle(fontSize: 9, color: context.textSecondary)),
      ]),
    ),
  );

  String _fmt(int v) {
    if (v >= 100000) return '${(v/100000).toStringAsFixed(1)}L';
    if (v >= 1000)   return '${(v/1000).toStringAsFixed(1)}K';
    return v.toString();
  }

  Widget _viewToggle() => Row(children: [
    GestureDetector(
      onTap: () => setState(() => _showChart = true),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: _showChart ? const Color(0xFFF59E0B) : context.cardColor,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
          border: Border.all(color: context.borderColor),
        ),
        child: Icon(Icons.bar_chart, size: 16, color: _showChart ? Colors.white : context.textSecondary),
      ),
    ),
    GestureDetector(
      onTap: () => setState(() => _showChart = false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: !_showChart ? const Color(0xFFF59E0B) : context.cardColor,
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
          border: Border.all(color: context.borderColor),
        ),
        child: Icon(Icons.list, size: 16, color: !_showChart ? Colors.white : context.textSecondary),
      ),
    ),
    const Spacer(),
    Text('₹${_pricePerLiter.toStringAsFixed(0)}/L  ·  ₹${_feedCostPerDay.toStringAsFixed(0)}/cow/day',
      style: TextStyle(fontSize: 10, color: context.textSecondary)),
  ]);

  Widget _chart() {
    if (_rows.isEmpty) return const EmptyStateWidget(
      icon: Icons.analytics_outlined,
      title: 'No Yield Data',
      subtitle: 'Milk yield versus cost analysis will appear here once records are added.',
    );
    final top = _rows.take(10).toList();
    final maxVal = top.fold<double>(0, (m, r) {
      final v = _toD(r['revenue']);
      return v > m ? v : m;
    });

    return Container(
      height: 260,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: BarChart(BarChartData(
        maxY: maxVal * 1.2,
        gridData: FlGridData(
          show: true,
          getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
          drawVerticalLine: false,
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 36,
            getTitlesWidget: (v, _) => Text('₹${_fmt(v.toInt())}',
              style: TextStyle(fontSize: 8, color: context.textSecondary)),
          )),
          bottomTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 22,
            getTitlesWidget: (v, _) {
              final i = v.toInt();
              if (i >= top.length) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(top[i]['tag_number']?.toString() ?? '',
                  style: TextStyle(fontSize: 8, color: context.textSecondary),
                  overflow: TextOverflow.ellipsis),
              );
            },
          )),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        barGroups: List.generate(top.length, (i) {
          final r = top[i];
          final rev  = _toD(r['revenue']);
          final feed = _toD(r['feed_cost']);
          return BarChartGroupData(x: i, barRods: [
            BarChartRodData(toY: rev,  color: const Color(0xFF15803D), width: 12, borderRadius: BorderRadius.circular(3)),
            BarChartRodData(toY: feed, color: const Color(0xFFDC2626), width: 12, borderRadius: BorderRadius.circular(3)),
          ]);
        }),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF1E293B),
            getTooltipItem: (group, _, rod, rodIndex) {
              final r = top[group.x.toInt()];
              final label = rodIndex == 0 ? 'Revenue' : 'Feed Cost';
              return BarTooltipItem(
                '${r['tag_number']}\n$label: ₹${rod.toY.toStringAsFixed(0)}',
                const TextStyle(color: Colors.white, fontSize: 11),
              );
            },
          ),
        ),
      )),
    );
  }

  Widget _table() => Column(
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(children: [
          Expanded(flex: 2, child: Text('Cow', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Expanded(child: Text('Milk (L)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary), textAlign: TextAlign.right)),
          Expanded(child: Text('Revenue', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary), textAlign: TextAlign.right)),
          Expanded(child: Text('Feed', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary), textAlign: TextAlign.right)),
          Expanded(child: Text('Profit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary), textAlign: TextAlign.right)),
        ]),
      ),
      ...(_rows.isEmpty
        ? [const EmptyStateWidget(
            icon: Icons.analytics_outlined,
            title: 'No Yield Data',
            subtitle: 'Milk yield versus cost analysis will appear here once records are added.',
          )]
        : _rows.map((r) {
            final profit = _toD(r['profit']);
            final pc = profit >= 0 ? const Color(0xFF15803D) : const Color(0xFFDC2626);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.borderColor)),
              ),
              child: Row(children: [
                Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r['tag_number']?.toString() ?? '',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  Text(r['breed']?.toString() ?? '',
                    style: TextStyle(fontSize: 10, color: context.textSecondary)),
                ])),
                Expanded(child: Text(_toD(r['total_milk']).toStringAsFixed(1),
                  style: TextStyle(fontSize: 12, color: context.textPrimary), textAlign: TextAlign.right)),
                Expanded(child: Text('₹${_fmt(_toD(r['revenue']).toInt())}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF15803D), fontWeight: FontWeight.w600), textAlign: TextAlign.right)),
                Expanded(child: Text('₹${_fmt(_toD(r['feed_cost']).toInt())}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626)), textAlign: TextAlign.right)),
                Expanded(child: Text('₹${_fmt(profit.abs().toInt())}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: pc), textAlign: TextAlign.right)),
              ]),
            );
          }).toList()),
    ],
  );
}
