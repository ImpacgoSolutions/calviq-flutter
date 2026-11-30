import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/feed_nutrition_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class FeedCostScreen extends StatefulWidget {
  const FeedCostScreen({super.key});

  @override
  State<FeedCostScreen> createState() => _FeedCostScreenState();
}

class _FeedCostScreenState extends State<FeedCostScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _days = 30;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FeedNutritionService.getFeedCostPerLitre(days: _days);
    if (!mounted) return;
    setState(() {
      _data = r;
      _loading = false;
    });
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
    final kpis = (_data['kpis'] as Map?) ?? {};
    final trend = (_data['trend'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final estCostDay = _n(kpis['est_cost_per_cow_day']);
    final milkPrice = _n(kpis['milk_price_per_litre']);

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('feed_cost'.tr(),
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w600),
            items: [7, 14, 30, 60].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _load(); },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF166634),
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(hp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

                // What is this screen
                _infoBanner(estCostDay, milkPrice),
                const SizedBox(height: 20),

                // KPI cards
                _kpiRow(kpis),
                const SizedBox(height: 8),

                // Colour guide
                _colourGuide(),
                const SizedBox(height: 20),

                // Cost per litre trend chart
                Text('DAILY COST PER LITRE — LAST $_days DAYS',
                    style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                        color: context.textSecondary, letterSpacing: 0.5)),
                const SizedBox(height: 12),
                trend.isEmpty ? _noDataCard() : _trendChart(trend),
                const SizedBox(height: 20),

                // Daily table
                if (trend.isNotEmpty) ...[
                  Text('DAILY BREAKDOWN (last 14 days)',
                      style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                          color: context.textSecondary, letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  _dailyTable(trend),
                  const SizedBox(height: 20),
                ],

                // Settings link
                _settingsCard(),
              ]),
            ),
          ),
    );
  }

  Widget _infoBanner(double estCostDay, double milkPrice) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.infoBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.infoBorderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF3B82F6), size: 16),
          const SizedBox(width: 8),
          Text('finance_how_to_use_title'.tr(),
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF1E40AF))),
        ]),
        const SizedBox(height: 8),
        Text(
          'Feed Cost per Litre = Total feed cost for the day ÷ Total litres of milk produced.\n\n'
          'Feed cost is taken from your Inventory transactions (quantity used × cost per kg). '
          'If no inventory costs are set, we use the estimated ₹${estCostDay.toInt()}/cow/day. '
          'Milk price is ₹${milkPrice.toInt()}/litre.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF1E40AF), height: 1.5),
        ),
      ]),
    );
  }

  Widget _colourGuide() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _colourDot(const Color(0xFF166534), 'Below ₹3/L', 'Excellent'),
          _colourDot(const Color(0xFFD97706), '₹3–₹5/L', 'Moderate'),
          _colourDot(const Color(0xFFDC2626), 'Above ₹5/L', 'High cost'),
        ],
      ),
    );
  }

  Widget _colourDot(Color color, String range, String label) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(range,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: _rfs(10), color: context.textSecondary)),
      ])),
    ]);
  }

  Widget _kpiRow(Map kpis) {
    return Row(children: [
      Expanded(child: _kpiCard('Cost/Litre\nToday', '₹${_n(kpis['today_cost_per_litre']).toStringAsFixed(2)}',
          Icons.water_drop, const Color(0xFF0891B2),
          'How much feed costs per litre of milk today')),
      const SizedBox(width: 8),
      Expanded(child: _kpiCard('Average\nCost/Litre', '₹${_n(kpis['avg_cost_per_litre']).toStringAsFixed(2)}',
          Icons.trending_down, const Color(0xFF166534),
          'Average over the selected period')),
      const SizedBox(width: 8),
      Expanded(child: _kpiCard('Total Feed\nCost Today', '₹${_n(kpis['today_feed_cost']).toInt()}',
          Icons.monetization_on, const Color(0xFFD97706),
          'Total feed spend for today')),
    ]);
  }

  Widget _kpiCard(String label, String value, IconData icon, Color color, String tooltip) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 6),
        Text(value, style: TextStyle(fontSize: _rfs(17), fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(10), color: context.textSecondary)),
        const SizedBox(height: 4),
        Text(tooltip, textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(9), color: const Color(0xFF94A3B8), fontStyle: FontStyle.italic)),
      ]),
    );
  }

  Widget _noDataCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.cardColor, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(children: [
        const Icon(Icons.bar_chart_outlined, size: 40, color: Color(0xFF94A3B8)),
        const SizedBox(height: 12),
        Text('dashboard_failed_to_load'.tr(),
            style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600, color: context.textPrimary)),
        const SizedBox(height: 8),
        Text('Start logging milk in the "Log Milk" button on the home screen. Once milk records exist, your cost per litre will appear here automatically.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: context.textSecondary, height: 1.5)),
      ]),
    );
  }

  Widget _trendChart(List<Map<String, dynamic>> trend) {
    final maxCostPerL = trend.map((r) => _n(r['cost_per_litre'])).reduce((a, b) => a > b ? a : b);
    final chartMax = maxCostPerL > 0 ? maxCostPerL * 1.3 : 10.0;
    return Container(
      height: 180,
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      decoration: BoxDecoration(
        color: context.cardColor, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: trend.map((r) {
          final cpl = _n(r['cost_per_litre']);
          final pct = chartMax > 0 ? cpl / chartMax : 0;
          final isEst = r['source'] == 'estimated';
          final barColor = cpl > 5 ? const Color(0xFFDC2626) : cpl > 3 ? const Color(0xFFD97706) : const Color(0xFF166534);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Flexible(
                  child: FractionallySizedBox(
                    heightFactor: pct.clamp(0.02, 1.0).toDouble(),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isEst ? barColor.withValues(alpha: 0.5) : barColor,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _dailyTable(List<Map<String, dynamic>> trend) {
    final recent = trend.reversed.take(14).toList();
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            Expanded(flex: 2, child: Text('health_date'.tr(), style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textSecondary))),
            Expanded(child: Text('Milk (L)', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textSecondary))),
            Expanded(child: Text('Feed Cost', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textSecondary))),
            Expanded(child: Text('₹/Litre', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textSecondary))),
          ]),
        ),
        const Divider(height: 1),
        ...recent.asMap().entries.map((e) {
          final r = e.value;
          final cpl = _n(r['cost_per_litre']);
          final cplColor = cpl > 5 ? const Color(0xFFDC2626) : cpl > 3 ? const Color(0xFFD97706) : const Color(0xFF166534);
          final isEst = r['source'] == 'estimated';
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(children: [
                Expanded(flex: 2, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_fmtDate(r['date']), style: TextStyle(fontSize: _rfs(13), color: context.textPrimary)),
                  if (isEst) Text('estimated', style: TextStyle(fontSize: _rfs(9), color: const Color(0xFF94A3B8))),
                ])),
                Expanded(child: Text(_n(r['milk_l']).toStringAsFixed(1), textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(13)))),
                Expanded(child: Text('₹${_n(r['feed_cost']).toInt()}', textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(13)))),
                Expanded(child: Text('₹${cpl.toStringAsFixed(2)}', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: cplColor))),
              ]),
            ),
            if (e.key < recent.length - 1) const Divider(height: 1, indent: 16),
          ]);
        }),
      ]),
    );
  }

  Widget _settingsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: context.iconBoxColor, borderRadius: BorderRadius.circular(10)),
          child: Icon(Icons.tune, color: context.iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Update Feed Cost & Milk Price Settings',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w600, color: context.textPrimary)),
          Text('Change the estimated feed cost per cow/day and milk price used for calculations.',
              style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
        ])),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () => context.push('/milk/quality'),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFF166534)),
          child: Text('more_settings'.tr(), style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); } catch (_) { return d.toString(); }
  }
}
