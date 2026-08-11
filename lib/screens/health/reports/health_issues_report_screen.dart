import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';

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
    final r = await ReportService.fetchHealthReport(
      filter:    _filter,
      priority:  _priority  == 'All' ? null : _priority,
      issueType: _issueType == 'All' ? null : _issueType,
      startDate: _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
      endDate:   _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
    );
    if (mounted) setState(() { _data = r; _isLoading = false; });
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
      default:         return const Color(0xFF6B7280);
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020), lastDate: now,
      initialDateRange: DateTimeRange(
        start: _customStart ?? now.subtract(const Duration(days: 30)),
        end:   _customEnd   ?? now,
      ),
      builder: (ctx, c) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(primary: Color(0xFF14532D))),
        child: c!,
      ),
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF8FAFC),
    body: SafeArea(child: Column(children: [
      _appBar(),
      _timelineRow(),
      _filterRow(),
      Expanded(child: _isLoading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFFEF4444)))
        : _body()),
    ])),
  );

  Widget _appBar() => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(children: [
      IconButton(onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 36, minHeight: 36)),
      const Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Health Issues Report',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        Text('Incident tracking & analysis',
          style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      ])),
      const SizedBox(width: 36),
    ]),
  );

  Widget _timelineRow() => Container(
    color: Colors.white,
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
        decoration: BoxDecoration(color: a ? _red : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(20)),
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
          color: a ? _red : const Color(0xFFF1F5F9),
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
    color: Colors.white,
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
        color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: val, isExpanded: true, isDense: true,
          style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
          items: items.map((i) => DropdownMenuItem(value: i, child: Text(i))).toList(),
          onChanged: cb,
        ),
      ),
    );

  Widget _body() {
    if (_data.isEmpty) return _empty();
    return ListView(padding: const EdgeInsets.all(16), children: [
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
      color: Colors.white, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: c.withOpacity(0.25)),
    ),
    child: Column(children: [
      Text(v, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c)),
      const SizedBox(height: 2),
      Text(l, textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280))),
    ]),
  ));

  Widget _chartCard() {
    final spots = _daily.asMap().entries.map((e) =>
      FlSpot(e.key.toDouble(), _d(e.value['count']))).toList();
    final maxY = spots.map((s) => s.y).fold(0.0, (a, b) => a > b ? a : b);
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB))),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Incident Trend',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const SizedBox(height: 14),
        SizedBox(height: 140, child: LineChart(LineChartData(
          minX: 0, maxX: (spots.length - 1).toDouble(),
          minY: 0, maxY: maxY * 1.3 + 1,
          gridData: FlGridData(show: true,
            getDrawingHorizontalLine: (_) => FlLine(color: const Color(0xFFF1F5F9), strokeWidth: 1),
            getDrawingVerticalLine:   (_) => FlLine(color: const Color(0xFFF1F5F9), strokeWidth: 1)),
          borderData: FlBorderData(show: true, border: Border.all(color: const Color(0xFFE5E7EB))),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 24,
              getTitlesWidget: (v, _) => Text('${v.toInt()}',
                style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280))))),
            bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 20,
              interval: (_daily.length / 5).ceilToDouble().clamp(1, 999),
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= _daily.length) return const SizedBox.shrink();
                try {
                  final d = DateTime.parse(_daily[i]['date'].toString());
                  return Text(DateFormat('d/M').format(d),
                    style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280)));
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
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE5E7EB))),
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Priority Breakdown',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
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
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE5E7EB))),
    padding: const EdgeInsets.all(16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Most Common Issues',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
      const SizedBox(height: 10),
      ..._topIssues.take(5).map((t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(t['issue_name']?.toString() ?? '—',
            style: const TextStyle(fontSize: 13, color: Color(0xFF374151)))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(12)),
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
          Text(msg, style: const TextStyle(fontSize: 12, color: Color(0xFF374151), height: 1.5)),
        ])),
      ]),
    );
  }

  Widget _listCard() => Container(
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE5E7EB))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Text('Issues (${_rows.length})',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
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
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
                const SizedBox(height: 2),
                Text('${r['cow_tag'] ?? '—'}  ·  ${_fmtDate(r['created_at']?.toString())}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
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

  Widget _empty() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.health_and_safety_outlined, size: 48, color: Color(0xFFCBD5E1)),
    const SizedBox(height: 12),
    const Text('No health issues for this period', style: TextStyle(color: Color(0xFF64748B))),
    const SizedBox(height: 8),
    TextButton(onPressed: () {
      setState(() { _filter = 'month'; _priority = 'All'; _issueType = 'All'; _customStart = null; _customEnd = null; });
      _load();
    }, child: const Text('Reset filters')),
  ]));
}
