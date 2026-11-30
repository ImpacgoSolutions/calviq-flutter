import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/milk_service.dart';
import '../../services/auth/api_client.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/animal_picker_scanner.dart';
import '../../widgets/animal_search_sheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class LactationCurveScreen extends StatefulWidget {
  const LactationCurveScreen({super.key});
  @override
  State<LactationCurveScreen> createState() => _LactationCurveScreenState();
}

class _LactationCurveScreenState extends State<LactationCurveScreen> {
  String _selectedCowId = '';
  String _selectedCowLabel = '';
  bool _loadingCows = true;
  bool _loadingCurve = false;
  Map<String, dynamic> _curveData = {};

  @override
  void initState() {
    super.initState();
    _loadCows();
  }

  // Only the first lactating cow is needed up front (auto-selected, newest
  // first as before); the picker searches the rest on demand instead of the
  // screen downloading every lactating cow.
  Future<void> _loadCows() async {
    try {
      final r = await ApiClient.get('/cows?status=Lactating&limit=1&sort_by=created_at&sort_order=desc');
      final List<dynamic> data = r is List ? r : (r is Map ? (r['data'] as List? ?? r['cows'] as List? ?? []) : []);
      if (!mounted) return;
      setState(() => _loadingCows = false);
      if (data.isNotEmpty) {
        final c = Map<String, dynamic>.from(data.first as Map);
        _selectCow(c['id'].toString(), c['tag_number']?.toString() ?? '', breed: c['breed']?.toString());
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCows = false);
    }
  }

  void _selectCow(String id, String tag, {String? breed}) {
    setState(() {
      _selectedCowId = id;
      _selectedCowLabel = (breed == null || breed.isEmpty) ? tag : '$tag — $breed';
    });
    _loadCurve(id);
  }

  Future<void> _pickCow() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => AnimalSearchSheet(
        includeCalves: false,
        cowFilters: const {'status': 'Lactating'},
        selectedId: _selectedCowId,
        mapCow: (r) => {'id': r['id']?.toString() ?? '', 'tag_number': r['tag_number']?.toString() ?? '', 'breed': r['breed']?.toString() ?? ''},
        mapCalf: (r) => r,
        displayName: (a) => '${a['tag_number']} — ${a['breed'] ?? ''}',
      ),
    );
    if (picked == null || (picked['id']?.toString() ?? '').isEmpty) return;
    _selectCow(picked['id'].toString(), picked['tag_number']?.toString() ?? '', breed: picked['breed']?.toString());
  }

  Future<void> _loadCurve(String cowId) async {
    setState(() => _loadingCurve = true);
    final data = await MilkService.getLactationCurve(cowId);
    if (mounted) setState(() { _curveData = data; _loadingCurve = false; });
  }

  List<FlSpot> get _actualSpots {
    final actual = _curveData['actual'] as List? ?? [];
    return actual
        .where((p) => p['dim'] != null && (p['actual'] ?? 0) > 0)
        .map((p) => FlSpot(
              (p['dim'] as num).toDouble(),
              (p['actual'] as num).toDouble(),
            ))
        .toList();
  }

  List<FlSpot> get _expectedSpots {
    final curve = _curveData['curve'] as List? ?? [];
    return curve
        .where((p) => p['dim'] != null && p['expected'] != null)
        .map((p) => FlSpot(
              (p['dim'] as num).toDouble(),
              (p['expected'] as num).toDouble(),
            ))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        Expanded(child: _loadingCows
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              _cowDropdown(),
              const SizedBox(height: 16),
              if (_loadingCurve)
                const Center(child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(color: Color(0xFF7C3AED)),
                ))
              else if (_selectedCowId.isNotEmpty) ...[
                _infoCards(),
                const SizedBox(height: 16),
                _chart(),
                const SizedBox(height: 16),
                _legend(),
              ],
            ])),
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
        Text('milk_lactation_curves'.tr(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('milk_lactation_desc'.tr(), style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]))),
      const SizedBox(width: 44),
    ]),
  );

  Widget _cowDropdown() => Row(children: [
    Expanded(child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      // Tap to search lactating cows (server search, 30 at a time)
      child: InkWell(
        onTap: _pickCow,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            Expanded(child: Text(
              _selectedCowId.isEmpty ? 'common_select'.tr() : _selectedCowLabel,
              style: TextStyle(fontSize: 14, color: _selectedCowId.isEmpty ? context.textSecondary : null),
              overflow: TextOverflow.ellipsis)),
            Icon(Icons.keyboard_arrow_down, color: context.textSecondary),
          ]),
        ),
      ),
    )),
    IconButton(
      icon: const Icon(Icons.qr_code_scanner),
      tooltip: 'Scan cow tag',
      onPressed: () async {
        final result = await Navigator.of(context).push<Map<String, dynamic>>(
          MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
        if (result != null) {
          // Same rule as the list: a lactating cow (the scanner returns its status)
          final tag = result['tag_number']?.toString() ?? '';
          final id = result['id']?.toString() ?? '';
          if (id.isNotEmpty && result['is_calf'] != true && result['status']?.toString() == 'Lactating') {
            _selectCow(id, tag, breed: result['breed']?.toString());
          }
        }
      },
    ),
  ]);

  Widget _infoCards() {
    final actual = _curveData['actual'] as List? ?? [];
    final calvingDate = _curveData['calvingDate']?.toString() ?? '—';
    final lactN = _curveData['lactationCount']?.toString() ?? '—';
    final peakActual = actual.isEmpty ? 0.0 :
        actual.fold<double>(0, (m, p) => (p['actual'] as num? ?? 0) > m ? (p['actual'] as num).toDouble() : m);
    return Row(children: [
      _infoTile('breeding_calving_records'.tr(), calvingDate.length >= 10 ? calvingDate.substring(0,10) : calvingDate, Icons.event),
      const SizedBox(width: 10),
      _infoTile('cow_profile_stat_lactation'.tr(), lactN, Icons.repeat),
      const SizedBox(width: 10),
      _infoTile('dashboard_lactation'.tr(), '${peakActual.toStringAsFixed(1)} L', Icons.trending_up),
    ]);
  }

  Widget _infoTile(String label, String value, IconData icon) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(children: [
        Icon(icon, size: 18, color: const Color(0xFF7C3AED)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text(label, style: TextStyle(fontSize: 9, color: context.textSecondary)),
      ]),
    ),
  );

  Widget _chart() {
    final actual   = _actualSpots;
    final expected = _expectedSpots;
    if (expected.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.show_chart_rounded,
        title: 'No Lactation Data',
        subtitle: 'Lactation curve data will appear here once milk records are added for this cow.',
      );
    }
    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: LineChart(LineChartData(
        minX: 0, maxX: 305, minY: 0,
        gridData: FlGridData(
          show: true,
          getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
          getDrawingVerticalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: context.borderColor),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 32,
            getTitlesWidget: (v, _) => Text('${v.toInt()}L', style: TextStyle(fontSize: 9, color: context.textSecondary)),
          )),
          bottomTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 22, interval: 60,
            getTitlesWidget: (v, _) => Text('${v.toInt()}d', style: TextStyle(fontSize: 9, color: context.textSecondary)),
          )),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          // Wood's expected curve
          LineChartBarData(
            spots: expected,
            isCurved: true,
            color: const Color(0xFF7C3AED),
            barWidth: 2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: const Color(0xFF7C3AED).withOpacity(0.05),
            ),
          ),
          // Actual daily yield
          if (actual.isNotEmpty)
            LineChartBarData(
              spots: actual,
              isCurved: false,
              color: const Color(0xFF15803D),
              barWidth: 0,
              dotData: FlDotData(
                show: true,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3,
                  color: const Color(0xFF15803D),
                  strokeWidth: 1,
                  strokeColor: Colors.white,
                ),
              ),
            ),
        ],
      )),
    );
  }

  Widget _legend() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
    _legendItem(const Color(0xFF7C3AED), 'milk_lactation_desc'.tr()),
    const SizedBox(width: 20),
    _legendItem(const Color(0xFF15803D), 'dashboard_daily_milk'.tr()),
  ]);

  Widget _legendItem(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 16, height: 3, color: c, margin: const EdgeInsets.only(right: 6)),
    Text(label, style: TextStyle(fontSize: 12, color: context.textPrimary)),
  ]);
}
