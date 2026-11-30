import 'package:flutter/material.dart';
import '../../../widgets/export_sheet.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/custom_date_range_picker.dart';
import '../../../widgets/empty_state.dart';

class HealthIssuesReportScreen extends StatefulWidget {
  const HealthIssuesReportScreen({super.key});
  @override
  State<HealthIssuesReportScreen> createState() => _HealthIssuesReportScreenState();
}

class _HealthIssuesReportScreenState extends State<HealthIssuesReportScreen> {
  String _filter    = 'month';
  String _priority  = 'All';
  String _issueType = 'All';
  bool   _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  static const _red   = Color(0xFFEF4444);
  static const _amber = Color(0xFFF59E0B);
  static const _green = Color(0xFF10B981);

  final _priorities = ['All', 'Critical', 'High', 'Medium', 'Low'];
  final _issueTypes = ['All', 'Udder Health', 'Reproduction', 'Calf Health', 'Hoof / Lameness'];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final r = await ReportService.fetchHealthReport(
        filter:    _filter,
        priority:  _priority  == 'All' ? null : _priority,
        issueType: _issueType == 'All' ? null : _issueType,
        startDate: _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
        endDate:   _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
      );
      if (mounted) setState(() { _data = r; });
    } catch (_) {
      if (mounted) setState(() { _data = {}; });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Map<String, dynamic> get _summary    => Map<String, dynamic>.from((_data['summary']           as Map?) ?? {});
  List<dynamic>        get _daily      => (_data['daily_data']        as List?) ?? [];
  List<dynamic>        get _rows       => (_data['data']              as List?) ?? [];
  List<dynamic>        get _pBreakdown => (_data['priority_breakdown'] as List?) ?? [];
  List<dynamic>        get _topIssues  => (_data['top_issues']        as List?) ?? [];

  int    _n(dynamic v) => int.tryParse(v?.toString() ?? '0') ?? 0;
  double _d(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  Color _priorityColor(String? p) {
    switch (p?.toLowerCase()) {
      case 'critical': return const Color(0xFF991B1B);
      case 'high':     return _red;
      case 'medium':   return _amber;
      case 'low':      return _green;
      default:         return context.textSecondary;
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  const Color(0xFFDC2626),
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _load();
    }
  }

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['health_issues', 'mastitis', 'vet_visits'],
      start: range.start, end: range.end,
      filters: {if (_priority != 'All') 'priority': _priority},
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.bgColor,
    body: SafeArea(child: Column(children: [
      _appBar(),
      _timelineRow(),
      _filterRow(),
      Expanded(child: _isLoading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFFEF4444)))
        : RefreshIndicator(
            onRefresh: _load,
            color: const Color(0xFF166634),
            child: _body(),
          )),
    ])),
  );

  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(children: [
      IconButton(onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36)),
      Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Health Issues Report',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('Incident tracking & analysis',
          style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ])),
      IconButton(
        onPressed: _export,
        icon: const Icon(Icons.file_download_outlined, size: 20),
        tooltip: 'Export', padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      ),
    ]),
  );

  Widget _timelineRow() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        _tChip('Today', 'day'), const SizedBox(width: 8),
        _tChip('7 Days', 'week'), const SizedBox(width: 8),
        _tChip('Month', 'month'), const SizedBox(width: 8),
        _tChip('Year', 'year'), const SizedBox(width: 8),
        _customChip(),
      ]),
    ),
  );

  Widget _tChip(String l, String v) {
    final a = _filter == v && _customStart == null;
    return GestureDetector(
      onTap: () { setState(() { _filter = v; _customStart = null; _customEnd = null; }); _load(); },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(color: a ? _red : context.neutralBgColor, borderRadius: BorderRadius.circular(20)),
        child: Text(l, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
          color: a ? Colors.white : const Color(0xFF64748B))),
      ),
    );
  }

  Widget _customChip() {
    final a = _filter == 'custom';
    final label = a && _customStart != null && _customEnd != null
        ? '${DateFormat('d MMM').format(_customStart!)} – ${DateFormat('d MMM').format(_customEnd!)}'
        : 'Custom Range';
    return GestureDetector(
      onTap: _pickRange,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: a ? _red : context.neutralBgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: a ? _red : const Color(0xFFCBD5E1)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.date_range, size: 14, color: a ? Colors.white : const Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
            color: a ? Colors.white : const Color(0xFF64748B))),
        ]),
      ),
    );
  }

  Widget _filterRow() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Row(children: [
      Expanded(child: _dd('Priority', _priorities, _priority, (v) { setState(() => _priority = v!); _load(); })),
      const SizedBox(width: 10),
      Expanded(child: _dd('Issue Type', _issueTypes, _issueType, (v) { setState(() => _issueType = v!); _load(); })),
    ]),
  );

  Widget _dd(String hint, List<String> items, String val, ValueChanged<String?> cb) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: context.bgColor, borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: val, isExpanded: true, isDense: true,
          style: TextStyle(fontSize: 13, color: context.textPrimary),
          items: items.map((i) => DropdownMenuItem(value: i, child: Text(i))).toList(),
          onChanged: cb,
        ),
      ),
    );

  Widget _body() {
    if (_data.isEmpty) return _empty();
    return ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
      _summaryRow(),
      const SizedBox(height: 14),
      if (_daily.isNotEmpty) ...[_chartCard(), const SizedBox(height: 14)],
      if (_pBreakdown.isNotEmpty) ...[_priorityBar(), const SizedBox(height: 14)],
      if (_topIssues.isNotEmpty) ...[_topCard(), const SizedBox(height: 14)],
      _insightCard(),
      const SizedBox(height: 14),
      _listCard(),
      const SizedBox(height: 24),
    ]);
  }

  Widget _summaryRow() => Row(children: [
    _statTile('Total',      '${_n(_summary['total_issues'])}',   _red),
    const SizedBox(width: 8),
    _statTile('High/Crit',  '${_n(_summary['high_priority'])}',  _amber),
    const SizedBox(width: 8),
    _statTile('Cows',       '${_n(_summary['affected_cows'])}',  const Color(0xFF8B5CF6)),
    const SizedBox(width: 8),
    _statTile('Resolved',   '${_n(_summary['treated_count'])}',  _green),
  ]);

  Widget _statTile(String l, String v, Color c) => Expanded(child: Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.cardColor, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: c.withOpacity(0.25)),
    ),
    child: Column(children: [
      Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c)),
      const SizedBox(height: 2),
      Text(l, textAlign: TextAlign.center,
        style: TextStyle(fontSize: 10, color: context.textSecondary)),
    ]),
  ));

  Widget _chartCard() {
    final spots = _daily.asMap().entries.map((e) =>
      FlSpot(e.key.toDouble(), _d(e.value['count']))).toList();
    final maxY = spots.map((s) => s.y).fold(0.0, (a, b) => a > b ? a : b);
    return Container(
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor)),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Incident Trend',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 14),
        SizedBox(height: 140, child: LineChart(LineChartData(
          minX: 0, maxX: spots.length <= 1 ? 1.0 : (spots.length - 1).toDouble(),
          minY: 0, maxY: maxY * 1.3 + 1,
          gridData: FlGridData(show: true,
            getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1),
            getDrawingVerticalLine:   (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
          borderData: FlBorderData(show: true, border: Border.all(color: context.borderColor)),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 24,
              getTitlesWidget: (v, _) => Text('${v.toInt()}',
                style: TextStyle(fontSize: 9, color: context.textSecondary)))),
            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 20,
              interval: (_daily.length / 5).ceilToDouble().clamp(1, 999),
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= _daily.length) return const SizedBox.shrink();
                try {
                  final d = DateTime.parse(_daily[i]['date'].toString());
                  return Text(DateFormat('d/M').format(d),
                    style: TextStyle(fontSize: 9, color: context.textSecondary));
                } catch (_) { return const SizedBox.shrink(); }
              })),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          lineBarsData: [LineChartBarData(
            spots: spots, isCurved: true, color: _red, barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: _red.withOpacity(0.08)),
          )],
        ))),
      ]),
    );
  }

  Widget _priorityBar() => Container(
    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.borderColor)),
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Priority Breakdown',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
      const SizedBox(height: 12),
      ..._pBreakdown.map((p) {
        final total = _n(_summary['total_issues']);
        final count = _n(p['count']);
        final pct   = total > 0 ? count / total : 0.0;
        final c     = _priorityColor(p['priority']?.toString());
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(width: 72, child: Text(p['priority']?.toString() ?? '—',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c))),
            Expanded(child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct, minHeight: 10,
                backgroundColor: c.withOpacity(0.1),
                valueColor: AlwaysStoppedAnimation(c),
              ),
            )),
            const SizedBox(width: 8),
            SizedBox(width: 30, child: Text('$count',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c))),
          ]),
        );
      }),
    ]),
  );

  Widget _topCard() => Container(
    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.borderColor)),
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Most Common Issues',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
      const SizedBox(height: 10),
      ..._topIssues.take(5).map((t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(t['issue_name']?.toString() ?? '—',
            style: TextStyle(fontSize: 13, color: context.textPrimary))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: context.errorBgColor, borderRadius: BorderRadius.circular(12)),
            child: Text('${_n(t['occurrence_count'])}×',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFDC2626))),
          ),
        ]),
      )),
    ]),
  );

  Widget _insightCard() {
    final total    = _n(_summary['total_issues']);
    final high     = _n(_summary['high_priority']);
    final resolved = _n(_summary['treated_count']);
    final pct      = total > 0 ? (resolved / total * 100).round() : 0;

    String msg; Color col; IconData ic;
    if (total == 0) {
      msg = 'No health issues this period. Great herd health!'; col = _green; ic = Icons.check_circle_outline;
    } else if (high > total * 0.4) {
      msg = '$high of $total issues are high priority. Immediate vet attention recommended.'; col = _red; ic = Icons.warning_amber_rounded;
    } else {
      msg = '$pct% of issues resolved. Monitor remaining ${ total - resolved} open case(s).'; col = _amber; ic = Icons.insights;
    }
    return Container(
      decoration: BoxDecoration(
        color: col.withOpacity(0.06), borderRadius: BorderRadius.circular(14),
        border: Border.all(color: col.withOpacity(0.25))),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ic, color: col, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Analysis', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: col)),
          const SizedBox(height: 4),
          Text(msg, style: TextStyle(fontSize: 12, color: context.textPrimary, height: 1.5)),
        ])),
      ]),
    );
  }

  Widget _listCard() => Container(
    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.borderColor)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Text('Issues (${_rows.length})',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
      ),
      const SizedBox(height: 8), const Divider(height: 1),
      ..._rows.take(50).map((r) {
        final priority = r['priority']?.toString() ?? 'Low';
        final c = _priorityColor(priority);
        return Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Container(width: 4, height: 40,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r['issue_name']?.toString() ?? '—',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
                const SizedBox(height: 2),
                Text('${r['cow_tag'] ?? '—'}  ·  ${_fmtDate(r['created_at']?.toString())}',
                  style: TextStyle(fontSize: 11, color: context.textSecondary)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Text(priority,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
              ),
            ]),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
        ]);
      }),
      if (_rows.length > 50)
        Padding(
          padding: const EdgeInsets.all(12),
          child: Center(child: Text('Showing 50 of ${_rows.length} issues',
            style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))))),
    ]),
  );

  String _fmtDate(String? d) {
    if (d == null) return '—';
    try { return DateFormat('d MMM yyyy').format(DateTime.parse(d)); }
    catch (_) { return d.length > 10 ? d.substring(0, 10) : d; }
  }

  Widget _empty() => const EmptyStateWidget(
    icon: Icons.health_and_safety_outlined,
    title: 'No Health Issue Data',
    subtitle: 'Health issue trends and statistics will appear here once records are added.',
    iconColor: Color(0xFF16A34A),
  );
}
