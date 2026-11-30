import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/custom_date_range_picker.dart';
import '../../../widgets/empty_state.dart';
import '../../../widgets/export_sheet.dart';

class MilkReportDetailScreen extends StatefulWidget {
  const MilkReportDetailScreen({super.key});
  @override
  State<MilkReportDetailScreen> createState() => _MilkReportDetailScreenState();
}

class _MilkReportDetailScreenState extends State<MilkReportDetailScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  bool _showForecast = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  static const _blue     = Color(0xFF3B82F6);
  static const _green    = Color(0xFF16A34A);
  static const _forecast = Color(0xFF8B5CF6);

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final r = await ReportService.fetchMilkReport(
        filter: _filter,
        startDate: _filter == 'custom' && _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
        endDate:   _filter == 'custom' && _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
      );
      if (mounted) setState(() { _data = r; });
    } catch (_) {
      if (mounted) setState(() { _data = {}; });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic> get _summary => (_data['summary'] as Map<String, dynamic>?) ?? {};
  List<dynamic>        get _daily   => (_data['daily_data'] as List?) ?? [];
  List<dynamic>        get _rows    => (_data['data'] as List?) ?? [];
  List<dynamic>        get _fc      => (_data['forecast'] as List?) ?? [];
  bool                 get _truncated => _data['detail_truncated'] == true;

  void _export([List<String> types = const ['milk_entries', 'bulk_tank', 'cow_scc']]) {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context, reportTypes: types, start: range.start, end: range.end);
  }

  double _n(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  // ── Chart data ────────────────────────────────────────────────────────
  List<FlSpot> get _actualSpots {
    final spots = <FlSpot>[];
    for (int i = 0; i < _daily.length; i++) {
      spots.add(FlSpot(i.toDouble(), _n(_daily[i]['total'])));
    }
    return spots;
  }

  List<FlSpot> get _forecastSpots {
    if (!_showForecast || _fc.isEmpty) return [];
    final base = _daily.length.toDouble();
    return _fc.asMap().entries.map((e) =>
      FlSpot(base + e.key, _n(e.value['predicted']))).toList();
  }

  String _dayLabel(int i) {
    if (i < _daily.length) {
      try {
        final d = DateTime.parse(_daily[i]['date'].toString());
        return DateFormat('d/M').format(d);
      } catch (_) { return ''; }
    }
    if (_showForecast) {
      final fi = i - _daily.length;
      if (fi >= 0 && fi < _fc.length) {
        try {
          final d = DateTime.parse(_fc[fi]['date'].toString());
          return DateFormat('d/M').format(d);
        } catch (_) { return ''; }
      }
    }
    return '';
  }

  // ── Timeline picker ───────────────────────────────────────────────────
  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  _blue,
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        _timeline(),
        Expanded(child: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF3B82F6)))
          : _data.isEmpty
            ? _empty()
            : RefreshIndicator(
                onRefresh: _load,
                color: const Color(0xFF166634),
                child: _body(),
              ),
        ),
      ])),
    );
  }

  // ── App bar ───────────────────────────────────────────────────────────
  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(children: [
      IconButton(onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36)),
      Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Milk Production Report',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('Production trends & forecast',
          style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ])),
      IconButton(
        onPressed: () => setState(() => _showForecast = !_showForecast),
        icon: Icon(_showForecast ? Icons.visibility : Icons.visibility_off,
          size: 20, color: _forecast),
        tooltip: _showForecast ? 'Hide forecast' : 'Show forecast',
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
      IconButton(
        onPressed: _export,
        icon: const Icon(Icons.file_download_outlined, size: 20),
        tooltip: 'Export',
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
    ]),
  );

  // ── Timeline selector ─────────────────────────────────────────────────
  Widget _timeline() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _chip('Today',   'day'),
        const SizedBox(width: 8),
        _chip('7 Days',  'week'),
        const SizedBox(width: 8),
        _chip('Month',   'month'),
        const SizedBox(width: 8),
        _customChip(),
      ]),
    ),
  );

  Widget _chip(String label, String value) {
    final active = _filter == value;
    return GestureDetector(
      onTap: () { setState(() { _filter = value; _customStart = null; _customEnd = null; }); _load(); },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _blue : context.neutralBgColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600,
          color: active ? Colors.white : const Color(0xFF64748B))),
      ),
    );
  }

  Widget _customChip() {
    final active = _filter == 'custom';
    final label = active && _customStart != null && _customEnd != null
        ? '${DateFormat('d MMM').format(_customStart!)} – ${DateFormat('d MMM').format(_customEnd!)}'
        : 'Custom';
    return GestureDetector(
      onTap: _pickCustomRange,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _blue : context.neutralBgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? _blue : const Color(0xFFCBD5E1)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.date_range, size: 14, color: active ? Colors.white : const Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600,
            color: active ? Colors.white : const Color(0xFF64748B))),
        ]),
      ),
    );
  }

  // ── Body ──────────────────────────────────────────────────────────────
  Widget _body() => ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
    _summaryCards(),
    const SizedBox(height: 16),
    _chartCard(),
    if (_showForecast && _fc.isNotEmpty) ...[
      const SizedBox(height: 16),
      _forecastCard(),
    ],
    const SizedBox(height: 16),
    if (_truncated) _truncatedNote(),
    _tableCard(),
    const SizedBox(height: 24),
  ]);

  // ── Summary cards ─────────────────────────────────────────────────────
  Widget _summaryCards() => Row(children: [
    _statCard('Total Milk',   '${_n(_summary['total_milk']).toStringAsFixed(1)} L',   Icons.water_drop, _blue),
    const SizedBox(width: 10),
    _statCard('Daily Avg',    '${_n(_summary['avg_daily_milk']).toStringAsFixed(1)} L', Icons.show_chart, _green),
    const SizedBox(width: 10),
    _statCard('Cows Milked',  '${_summary['active_cows'] ?? 0}',                       Icons.agriculture, const Color(0xFF7C3AED)),
  ]);

  Widget _statCard(String label, String value, IconData icon, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(height: 8),
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]),
    ),
  );

  // ── Trend + forecast chart ────────────────────────────────────────────
  Widget _chartCard() {
    final actual   = _actualSpots;
    final forecast = _forecastSpots;
    final allSpots = [...actual, ...forecast];
    if (allSpots.isEmpty) return const SizedBox.shrink();

    final maxY = allSpots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final totalPoints = _daily.length + (_showForecast ? _fc.length : 0);

    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Production Trend',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary))),
          if (_showForecast) _legendDot(_forecast, 'Forecast'),
          const SizedBox(width: 12),
          _legendDot(_blue, 'Actual'),
        ]),
        const SizedBox(height: 16),
        SizedBox(height: 200, child: LineChart(LineChartData(
          minX: 0, maxX: (totalPoints - 1).toDouble(),
          minY: 0, maxY: maxY * 1.2,
          gridData: FlGridData(
            show: true,
            getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
            getDrawingVerticalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: true, border: Border.all(color: context.borderColor)),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(sideTitles: SideTitles(
              showTitles: true, reservedSize: 38,
              getTitlesWidget: (v, _) => Text('${v.toInt()}L',
                style: TextStyle(fontSize: 9, color: context.textSecondary)),
            )),
            bottomTitles: AxisTitles(sideTitles: SideTitles(
              showTitles: true, reservedSize: 24, interval: (totalPoints / 5).ceilToDouble().clamp(1, 999),
              getTitlesWidget: (v, _) => Text(_dayLabel(v.toInt()),
                style: TextStyle(fontSize: 9, color: context.textSecondary)),
            )),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          lineBarsData: [
            // Actual
            LineChartBarData(
              spots: actual, isCurved: true, color: _blue, barWidth: 2.5,
              dotData: FlDotData(show: actual.length <= 14, getDotPainter: (_, __, ___, ____) =>
                FlDotCirclePainter(radius: 3, color: _blue, strokeWidth: 1.5, strokeColor: Colors.white)),
              belowBarData: BarAreaData(show: true, color: _blue.withOpacity(0.08)),
            ),
            // Forecast
            if (_showForecast && forecast.isNotEmpty)
              LineChartBarData(
                spots: forecast, isCurved: true,
                color: _forecast, barWidth: 2,
                dashArray: [6, 4],
                dotData: FlDotData(show: true, getDotPainter: (_, __, ___, ____) =>
                  FlDotCirclePainter(radius: 2.5, color: _forecast, strokeWidth: 1, strokeColor: Colors.white)),
                belowBarData: BarAreaData(show: true, color: _forecast.withOpacity(0.05)),
              ),
          ],
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touchedSpots) => touchedSpots.map((s) {
                final label = s.barIndex == 0 ? 'Actual' : 'Forecast';
                return LineTooltipItem('$label\n${s.y.toStringAsFixed(1)} L',
                  TextStyle(color: s.bar.color, fontWeight: FontWeight.w700, fontSize: 12));
              }).toList(),
            ),
          ),
        ))),
      ]),
    );
  }

  Widget _legendDot(Color color, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 12, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 4),
    Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary)),
  ]);

  // ── Forecast insight card ─────────────────────────────────────────────
  Widget _forecastCard() {
    final avgForecast = _fc.isEmpty ? 0.0 :
      _fc.map((f) => _n(f['predicted'])).reduce((a, b) => a + b) / _fc.length;
    final currentAvg = _n(_summary['avg_daily_milk']);
    final diff = currentAvg > 0 ? ((avgForecast - currentAvg) / currentAvg * 100) : 0.0;
    final isUp = diff >= 0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          _forecast.withOpacity(0.08), _forecast.withOpacity(0.02)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _forecast.withOpacity(0.3)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _forecast.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.auto_graph, color: Color(0xFF8B5CF6), size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('14-Day Forecast', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF8B5CF6))),
            Text('Based on 30-day rolling average', style: TextStyle(fontSize: 11, color: context.textSecondary)),
          ])),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isUp ? context.successBorderColor : context.errorBgColor,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(isUp ? Icons.trending_up : Icons.trending_down, size: 14,
                color: isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626)),
              const SizedBox(width: 4),
              Text('${isUp ? '+' : ''}${diff.toStringAsFixed(1)}%',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                  color: isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _forecastStat('Avg Daily', '${avgForecast.toStringAsFixed(1)} L'),
          const SizedBox(width: 16),
          _forecastStat('Next 7 Days', '${(_fc.take(7).map((f) => _n(f['predicted'])).fold(0.0, (a, b) => a + b)).toStringAsFixed(1)} L'),
          const SizedBox(width: 16),
          _forecastStat('Next 14 Days', '${(_fc.map((f) => _n(f['predicted'])).fold(0.0, (a, b) => a + b)).toStringAsFixed(1)} L'),
        ]),
        const SizedBox(height: 10),
        Text(
          isUp
            ? 'Production is trending upward. Maintain current feeding regime to achieve the forecast.'
            : 'Production may decline slightly. Review cow nutrition and monitor herd health.',
          style: TextStyle(fontSize: 12, color: context.textPrimary, height: 1.5),
        ),
      ]),
    );
  }

  Widget _forecastStat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF8B5CF6))),
      Text(label, style: TextStyle(fontSize: 10, color: context.textSecondary)),
    ],
  );

  // ── Detail cap note (server returns the latest 1,000 per-cow rows) ────
  Widget _truncatedNote() => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(children: [
      Icon(Icons.info_outline, size: 16, color: context.textSecondary),
      const SizedBox(width: 6),
      Expanded(child: Text(
        'Showing the latest ${NumberFormat.decimalPattern().format((_data['detail_limit'] as num?) ?? 1000)} entries — export for the full data',
        style: TextStyle(fontSize: 12, color: context.textSecondary))),
      TextButton(
        onPressed: () => _export(const ['milk_entries']),
        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 32)),
        child: const Text('Export'),
      ),
    ]),
  );

  // ── Data table ────────────────────────────────────────────────────────
  Widget _tableCard() => Container(
    decoration: BoxDecoration(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.borderColor),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Row(children: [
          Expanded(child: Text('Daily Records',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Text('${_rows.length} entries',
            style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ]),
      ),
      const SizedBox(height: 8),
      Container(
        color: context.bgColor,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Expanded(flex: 2, child: Text('Cow', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Expanded(flex: 2, child: Text('Date', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Expanded(child: Text('Morn.', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Expanded(child: Text('Eve.', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
          Expanded(child: Text('Total', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.textPrimary))),
        ]),
      ),
      const Divider(height: 1),
      ListView.separated(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: _rows.take(50).length,
        separatorBuilder: (_, __) => const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (_, i) {
          final r = _rows[i];
          final total = _n(r['total_milk']);
          final isHigh = total >= 20;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(children: [
              Expanded(flex: 2, child: Text(r['cow_name']?.toString() ?? '—',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textPrimary))),
              Expanded(flex: 2, child: Text(_fmtDate(r['date']?.toString()),
                style: TextStyle(fontSize: 12, color: context.textSecondary))),
              Expanded(child: Text('${_n(r['morning']).toStringAsFixed(1)}L',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12, color: Color(0xFF3B82F6)))),
              Expanded(child: Text('${_n(r['evening']).toStringAsFixed(1)}L',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 12, color: Color(0xFF8B5CF6)))),
              Expanded(child: Text('${total.toStringAsFixed(1)}L',
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                  color: isHigh ? const Color(0xFF16A34A) : context.textPrimary))),
            ]),
          );
        },
      ),
      if (_rows.length > 50)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Center(child: Text('Showing 50 of ${_rows.length} records',
            style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)))),
        ),
    ]),
  );

  String _fmtDate(String? d) {
    if (d == null) return '—';
    try { return DateFormat('d MMM yyyy').format(DateTime.parse(d)); }
    catch (_) { return d; }
  }

  Widget _empty() => const EmptyStateWidget(
    icon: Icons.water_drop_outlined,
    title: 'No Milk Report Data',
    subtitle: 'Milk production trends for the selected period will appear here.',
  );
}
