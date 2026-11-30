import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/milk_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class MilkDashboardScreen extends StatefulWidget {
  const MilkDashboardScreen({super.key});
  @override
  State<MilkDashboardScreen> createState() => _MilkDashboardScreenState();
}

class _MilkDashboardScreenState extends State<MilkDashboardScreen> {
  bool _loading = true;
  Map<String, dynamic> _today = {};
  List<Map<String, dynamic>> _trend = [];
  int _qualityAlertCount = 0; // only the count is shown here

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        MilkService.getHerdSummary(days: 7),
        MilkService.getQualityAlerts(limit: 0), // count only (was the full list)
      ]);
      if (!mounted) return;
      final summary = results[0];
      final qualityData = results[1];
      setState(() {
        _today  = Map<String, dynamic>.from(summary['today'] ?? {});
        _trend  = List<Map<String, dynamic>>.from(summary['trend'] ?? []);
        final total = qualityData['total'];
        _qualityAlertCount = total is num ? total.toInt() : (qualityData['alerts'] as List? ?? const []).length;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(hp),
        const Divider(height: 1, color: Color(0xFFE7E5E4)),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF15803D),
              child: ListView(
                padding: EdgeInsets.symmetric(horizontal: hp, vertical: 16),
                children: [
                  _todayCard(),
                  const SizedBox(height: 16),
                  _weekTrend(),
                  const SizedBox(height: 20),
                  Text('milk_features'.tr(), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  const SizedBox(height: 12),
                  _featureGrid(),
                ],
              ),
            )),
      ])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/log-milk'),
        icon: const Icon(Icons.add),
        label: Text('milk_log_milk'.tr()),
        backgroundColor: const Color(0xFF15803D),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _appBar(double hp) => Container(
    color: context.cardColor,
    padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      Expanded(child: Center(child: Text('milk_title'.tr(),
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)))),
      const SizedBox(width: 44, height: 44),
    ]),
  );

  Widget _todayCard() {
    final totalMilk  = double.tryParse(_today['total_milk']?.toString() ?? '0') ?? 0;
    final cowCount   = _today['cow_count'] as int? ?? 0;
    final avgPerCow  = cowCount > 0 ? totalMilk / cowCount : 0.0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF15803D), Color(0xFF16A34A)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.water_drop, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text('milk_todays_total'.tr(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
          const Spacer(),
          Text(DateFormat('MMM d').format(DateTime.now()),
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Text('${totalMilk.toStringAsFixed(1)} ${'milk_unit_l'.tr()}',
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Colors.white)),
        const SizedBox(height: 12),
        Row(children: [
          Flexible(child: _statPill('milk_cows_milked'.tr(args: ['$cowCount']))),
          const SizedBox(width: 8),
          if (avgPerCow > 0) Flexible(child: _statPill('milk_l_cow_avg'.tr(args: [avgPerCow.toStringAsFixed(1)]))),
          if (_qualityAlertCount > 0) ...[
            const SizedBox(width: 8),
            Flexible(child: _statPill('milk_quality_alerts'.tr(args: ['$_qualityAlertCount']), isAlert: true)),
          ],
        ]),
      ]),
    );
  }

  Widget _statPill(String label, {bool isAlert = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: isAlert ? const Color(0xFFDC2626) : Colors.white.withOpacity(0.2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
  );

  Widget _weekTrend() {
    if (_trend.isEmpty) return const SizedBox.shrink();
    final maxMilk = _trend.fold<double>(0, (m, r) {
      final v = double.tryParse(r['total_milk']?.toString() ?? '0') ?? 0;
      return v > m ? v : m;
    });
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('milk_7day_trend'.tr(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: _trend.map((row) {
            final milk = double.tryParse(row['total_milk']?.toString() ?? '0') ?? 0;
            final frac = maxMilk > 0 ? milk / maxMilk : 0.0;
            final date = row['entry_date']?.toString() ?? '';
            final label = date.length >= 10
                ? DateFormat('E').format(DateTime.parse(date.substring(0,10)))
                : '';
            return Expanded(child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(children: [
                Text('${milk.toStringAsFixed(0)}',
                  style: TextStyle(fontSize: 8, color: context.textSecondary)),
                const SizedBox(height: 2),
                Container(
                  height: 60 * frac + 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFF15803D),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 9, color: context.textSecondary)),
              ]),
            ));
          }).toList(),
        ),
      ]),
    );
  }

  Widget _featureGrid() {
    final features = [
      _Feature('milk_lactation_curves'.tr(), Icons.show_chart, const Color(0xFF7C3AED), '/milk/lactation-curve',
          'milk_lactation_desc'.tr()),
      _Feature('milk_bulk_tank'.tr(), Icons.inventory_2_outlined, const Color(0xFF0891B2), '/milk/bulk-tank',
          'milk_bulk_tank_desc'.tr()),
      _Feature('milk_quality_alerts_label'.tr(), Icons.health_and_safety_outlined, const Color(0xFFDC2626), '/milk/quality',
          _qualityAlertCount > 0 ? 'milk_alerts_pending'.tr(args: ['$_qualityAlertCount']) : 'milk_all_normal'.tr(),
          badge: _qualityAlertCount),
      _Feature('milk_yield_vs_cost'.tr(), Icons.bar_chart, const Color(0xFFF59E0B), '/milk/yield-vs-cost',
          'milk_yield_vs_cost_desc'.tr()),
    ];
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.2,
      children: features.map(_buildCard).toList(),
    );
  }

  Widget _buildCard(_Feature f) => GestureDetector(
    onTap: () => context.push(f.route),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4)],
      ),
      child: Stack(children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(color: f.color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(f.icon, color: f.color, size: 20),
          ),
          const SizedBox(height: 10),
          Text(f.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
          const SizedBox(height: 3),
          Text(f.subtitle, style: TextStyle(fontSize: 10, color: context.textSecondary), maxLines: 2, overflow: TextOverflow.ellipsis),
        ]),
        if (f.badge > 0)
          Positioned(top: 0, right: 0, child: Container(
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(color: Color(0xFFDC2626), shape: BoxShape.circle),
            child: Text('${f.badge}', style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
          )),
        Positioned(bottom: 0, right: 0, child: Icon(Icons.chevron_right, size: 16, color: f.color)),
      ]),
    ),
  );
}

class _Feature {
  final String title, subtitle, route;
  final IconData icon;
  final Color color;
  final int badge;
  const _Feature(this.title, this.icon, this.color, this.route, this.subtitle, {this.badge = 0});
}
