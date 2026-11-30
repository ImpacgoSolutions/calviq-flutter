import 'package:flutter/material.dart';
import '../../../widgets/export_sheet.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/custom_date_range_picker.dart';

class ReproductionReportScreen extends StatefulWidget {
  const ReproductionReportScreen({super.key});
  @override
  State<ReproductionReportScreen> createState() => _ReproductionReportScreenState();
}

class _ReproductionReportScreenState extends State<ReproductionReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  static const _pink     = Color(0xFFEC4899);
  static const _darkPink = Color(0xFFBE185D);
  static const _blue     = Color(0xFF3B82F6);
  static const _teal     = Color(0xFF14B8A6);

  final List<String> _filters = ['day', 'week', 'month', 'year', 'custom'];

  @override
  void initState() { super.initState(); _loadReport(); }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  _darkPink,
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _loadReport();
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ReportService.fetchReproductionReport(
        filter:    _filter,
        startDate: _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
        endDate:   _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
      );
      if (mounted) setState(() => _data = res);
    } catch (_) {
      if (mounted) _showSnack('Unable to load report — check connection');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getDateRange() {
    if (_filter == 'custom' && _customStart != null && _customEnd != null) {
      return '${DateFormat('dd MMM').format(_customStart!)} – ${DateFormat('dd MMM yyyy').format(_customEnd!)}';
    }
    final now = DateTime.now();
    switch (_filter) {
      case 'day':  return DateFormat('dd MMM yyyy').format(now);
      case 'week':
        final s = now.subtract(Duration(days: now.weekday - 1));
        return '${DateFormat('dd MMM').format(s)} – ${DateFormat('dd MMM yyyy').format(s.add(const Duration(days: 6)))}';
      case 'year': return DateFormat('yyyy').format(now);
      default:     return DateFormat('MMMM yyyy').format(now);
    }
  }

  int _i(dynamic v) => int.tryParse(v?.toString() ?? '0') ?? 0;
  double _d(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString().split('T')[0]; }
  }

  // ── Monthly bar chart ─────────────────────────────────────────────────────

  List<BarChartGroupData> _buildBars() {
    final monthly = (_data['monthly_events'] as List?) ?? [];
    return List.generate(monthly.length, (i) {
      final m = monthly[i];
      return BarChartGroupData(x: i, barRods: [
        BarChartRodData(toY: _d(m['services']), color: _pink,   width: 8, borderRadius: BorderRadius.circular(4)),
        BarChartRodData(toY: _d(m['calvings']), color: _blue,   width: 8, borderRadius: BorderRadius.circular(4)),
        BarChartRodData(toY: _d(m['heats']),   color: _teal,   width: 8, borderRadius: BorderRadius.circular(4)),
      ], barsSpace: 3);
    });
  }

  double _barMaxY() {
    final monthly = (_data['monthly_events'] as List?) ?? [];
    double max = 4;
    for (final m in monthly) {
      final v = [_d(m['services']), _d(m['calvings']), _d(m['heats'])].reduce((a, b) => a > b ? a : b);
      if (v > max) max = v;
    }
    return (max + 2).ceilToDouble();
  }

  // ── Event type helpers ────────────────────────────────────────────────────

  IconData _eventIcon(String? type) {
    switch (type) {
      case 'ai_service':       return Icons.vaccines_rounded;
      case 'natural_service':  return Icons.male_rounded;
      case 'pregnancy_check':  return Icons.monitor_heart_rounded;
      case 'calving':          return Icons.child_friendly_rounded;
      case 'heat':             return Icons.thermostat_rounded;
      case 'abortion':         return Icons.warning_rounded;
      default:                 return Icons.circle_rounded;
    }
  }

  Color _eventColor(String? type) {
    switch (type) {
      case 'ai_service':      return _pink;
      case 'natural_service': return const Color(0xFFEC4899);
      case 'pregnancy_check': return _blue;
      case 'calving':         return const Color(0xFF10B981);
      case 'heat':            return _teal;
      case 'abortion':        return const Color(0xFFEF4444);
      default:                return const Color(0xFF64748B);
    }
  }

  String _eventLabel(String? type) {
    switch (type) {
      case 'ai_service':      return 'AI Service';
      case 'natural_service': return 'Natural Service';
      case 'pregnancy_check': return 'Pregnancy Check';
      case 'calving':         return 'Calving';
      case 'heat':            return 'Heat Detected';
      case 'abortion':        return 'Abortion';
      default:                return type ?? 'Event';
    }
  }

  String _eventDetail(Map e) {
    switch (e['record_type']) {
      case 'ai_service':
        final tech = e['technician'] ?? '';
        return tech.isNotEmpty ? 'Technician: $tech' : 'AI Insemination';
      case 'pregnancy_check':
        final res = e['preg_result'] ?? 'pending';
        return 'Result: ${res[0].toUpperCase()}${res.substring(1)}';
      case 'calving':
        final sex = e['calf_sex'] ?? 'unknown';
        final alive = e['calf_alive'] == true ? 'alive' : 'deceased';
        return 'Calf: $sex · $alive';
      case 'heat':
        final intensity = _i(e['heat_intensity']);
        final label = intensity == 1 ? 'Low' : intensity == 2 ? 'Medium' : 'High';
        return 'Intensity: $label';
      default:
        return e['notes']?.toString() ?? '';
    }
  }

  // ── PDF Export ─────────────────────────────────────────────────────────────

  Future<void> _sharePDF() async {
    final pdf      = pw.Document();
    final summary  = (_data['summary']           as Map?) ?? {};
    final events   = (_data['data']              as List?) ?? [];
    final upcoming = (_data['upcoming_calvings'] as List?) ?? [];

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(child: pw.Text('Reproduction Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('Period: ${_getDateRange()}',
            style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('AI Services',     '${summary['total_ai'] ?? 0}'),
            _ps('Calvings',        '${summary['total_calvings'] ?? 0}'),
            _ps('Conception Rate', '${summary['conception_rate'] ?? 0}%'),
            _ps('Avg Days Open',   '${summary['avg_days_open'] ?? 0}d'),
          ]),
        ),
        pw.SizedBox(height: 20),
        if (upcoming.isNotEmpty) ...[
          pw.Text('Upcoming Calvings', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
                children: ['Cow Tag', 'Expected Date', 'Days Remaining']
                    .map((h) => _pc(h, isHeader: true)).toList()),
              ...upcoming.map((c) => pw.TableRow(children: [
                _pc(c['cow_tag'] ?? '-'),
                _pc(_fmtDate(c['expected_delivery_date'])),
                _pc('${c['days_remaining'] ?? '-'}d'),
              ])),
            ],
          ),
          pw.SizedBox(height: 20),
        ],
        pw.Text('Reproduction Events', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.5),
            1: const pw.FlexColumnWidth(1.5),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(3),
          },
          children: [
            pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
              children: ['Date', 'Cow Tag', 'Event', 'Detail']
                  .map((h) => _pc(h, isHeader: true)).toList()),
            ...events.take(50).map((e) => pw.TableRow(children: [
              _pc(_fmtDate(e['event_date'])),
              _pc(e['cow_tag'] ?? '-'),
              _pc(_eventLabel(e['record_type'])),
              _pc(_eventDetail(e)),
            ])),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Align(alignment: pw.Alignment.bottomRight,
            child: pw.Text('Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)))),
      ],
    ));
    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'reproduction_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [pw.Text(t, style: pw.TextStyle(fontSize: 9)), pw.SizedBox(height: 3),
        pw.Text(v, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))]));

  pw.Widget _pc(String text, {bool isHeader = false}) =>
      pw.Container(padding: const pw.EdgeInsets.all(6),
          child: pw.Text(text, style: pw.TextStyle(fontSize: 9, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // ── Build ──────────────────────────────────────────────────────────────────

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['calving_records', 'inseminations', 'heat_detection', 'pregnancy_scans', 'dry_cows'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary  = (_data['summary']           as Map?) ?? {};
    final monthly  = (_data['monthly_events']    as List?) ?? [];
    final upcoming = (_data['upcoming_calvings'] as List?) ?? [];
    final events   = (_data['data']              as List?) ?? [];
    final cr       = _d(summary['conception_rate']);

    return Scaffold(
      backgroundColor: context.bgColor,
      body: RefreshIndicator(
        onRefresh: _loadReport,
        color: const Color(0xFF166634),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Header ─────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: _darkPink,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.file_download_outlined, color: Colors.white), tooltip: 'Export', onPressed: _export),
              IconButton(
                icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
                onPressed: _sharePDF,
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0xFFEC4899), Color(0xFFBE185D)]),
                ),
                child: SafeArea(child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    const Icon(Icons.favorite_rounded, color: Colors.white70, size: 28),
                    const SizedBox(height: 8),
                    const Text('Reproduction Report',
                        style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(_getDateRange(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ]),
                )),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: _darkPink,
                padding: const EdgeInsets.only(bottom: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: _filters.map((f) {
                      final sel = _filter == f;
                      final label = f == 'custom'
                          ? (sel && _customStart != null ? DateFormat('dd MMM').format(_customStart!) : 'CUSTOM')
                          : f.toUpperCase();
                      return GestureDetector(
                        onTap: () {
                          if (f == 'custom') {
                            _pickRange();
                          } else {
                            setState(() { _filter = f; _customStart = null; _customEnd = null; });
                            _loadReport();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: sel ? Colors.white : Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                              color: sel ? _darkPink : Colors.white)),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),

          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _pink)))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── KPI Cards ───────────────────────────────────────
                    Row(children: [
                      _kpiCard('AI Services', '${_i(summary['total_ai'])}',
                          Icons.vaccines_rounded, _pink, context.pinkBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Calvings', '${_i(summary['total_calvings'])}',
                          Icons.child_friendly_rounded, const Color(0xFF10B981), context.successBgColor),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      _kpiCard('Conception Rate', '${cr.toStringAsFixed(1)}%',
                          Icons.monitor_heart_rounded, _blue, context.infoBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Avg Days Open', '${_i(summary['avg_days_open'])}d',
                          Icons.calendar_today_rounded, _teal, context.skyBgColor),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      _kpiCard('Heats Detected', '${_i(summary['total_heats'])}',
                          Icons.thermostat_rounded, const Color(0xFFD97706), context.amberBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Pregnancies', '${_i(summary['pregnancies_confirmed'])}',
                          Icons.pregnant_woman_rounded, const Color(0xFF8B5CF6), context.purpleBgColor),
                    ]),
                    const SizedBox(height: 24),

                    // ── Monthly Bar Chart ───────────────────────────────
                    if (monthly.isNotEmpty) ...[
                      Text('MONTHLY ACTIVITY (LAST 6 MONTHS)',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                              color: context.textSecondary, letterSpacing: 0.8)),
                      const SizedBox(height: 6),
                      Row(children: [
                        _legendDot(_pink,  'Services'),
                        const SizedBox(width: 12),
                        _legendDot(_blue,  'Calvings'),
                        const SizedBox(width: 12),
                        _legendDot(_teal,  'Heats'),
                      ]),
                      const SizedBox(height: 10),
                      Container(
                        height: 210,
                        padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                        decoration: BoxDecoration(
                            color: context.cardColor, borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                        child: BarChart(BarChartData(
                          maxY: _barMaxY(),
                          gridData: FlGridData(show: true, drawVerticalLine: false,
                              getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            bottomTitles: AxisTitles(sideTitles: SideTitles(
                              showTitles: true, reservedSize: 28,
                              getTitlesWidget: (v, _) {
                                final idx = v.toInt();
                                if (idx < 0 || idx >= monthly.length) return const SizedBox();
                                final month = monthly[idx]['month']?.toString() ?? '';
                                return Padding(padding: const EdgeInsets.only(top: 4),
                                  child: Text(month.split(' ').first,
                                      style: TextStyle(fontSize: 10, color: context.textSecondary)));
                              },
                            )),
                            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          ),
                          barGroups: _buildBars(),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipItem: (group, gi, rod, ri) {
                                final labels = ['Services', 'Calvings', 'Heats'];
                                return BarTooltipItem('${labels[ri]}: ${rod.toY.toInt()}',
                                    const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600));
                              },
                            ),
                          ),
                        )),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // ── Upcoming Calvings ────────────────────────────────
                    if (upcoming.isNotEmpty) ...[
                      Text('UPCOMING CALVINGS',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                              color: context.textSecondary, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      ...upcoming.map((c) => _calvingRow(c)),
                      const SizedBox(height: 24),
                    ],

                    // ── Event List ───────────────────────────────────────
                    Text('EVENTS',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    if (events.isEmpty)
                      _emptyState('No events found for this period')
                    else
                      ...events.map((e) => _eventRow(e)),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  // ── Widget helpers ─────────────────────────────────────────────────────────

  Widget _kpiCard(String title, String value, IconData icon, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.cardColor, borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
        child: Row(children: [
          Container(width: 42, height: 42,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 22)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
            Text(title, style: TextStyle(fontSize: 11, color: context.textSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
        ]),
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Row(children: [
    Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
    const SizedBox(width: 5),
    Text(label, style: TextStyle(fontSize: 12, color: context.textSecondary)),
  ]);

  Widget _calvingRow(Map c) {
    final days = _i(c['days_remaining']);
    final urgent = days <= 7;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12),
          border: urgent ? Border.all(color: const Color(0xFFFBBF24).withOpacity(0.4)) : null,
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6)]),
      child: Row(children: [
        Container(width: 40, height: 40,
            decoration: BoxDecoration(
                color: urgent ? context.warningBgColor : context.successBgColor,
                borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.child_friendly_rounded,
                color: urgent ? const Color(0xFFD97706) : const Color(0xFF10B981), size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c['cow_tag'] ?? 'Unknown',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary)),
          Text('Expected: ${_fmtDate(c['expected_delivery_date'])}',
              style: TextStyle(fontSize: 11, color: context.textSecondary)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: urgent ? context.warningBgColor : context.successBgColor,
              borderRadius: BorderRadius.circular(8)),
          child: Text('${days}d',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13,
                  color: urgent ? const Color(0xFFD97706) : const Color(0xFF10B981))),
        ),
      ]),
    );
  }

  Widget _eventRow(Map e) {
    final type  = e['record_type'] as String?;
    final color = _eventColor(type);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 40, height: 40,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
            child: Icon(_eventIcon(type), color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(_eventLabel(type),
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: context.textPrimary))),
            Text(_fmtDate(e['event_date']),
                style: TextStyle(fontSize: 11, color: context.textSecondary)),
          ]),
          const SizedBox(height: 2),
          Row(children: [
            Text('Cow: ${e['cow_tag'] ?? '—'}',
                style: TextStyle(fontSize: 11, color: context.textSecondary)),
            if (_eventDetail(e).isNotEmpty) ...[
              Text('  ·  ', style: TextStyle(color: context.textSecondary)),
              Expanded(child: Text(_eventDetail(e),
                  style: TextStyle(fontSize: 11, color: context.textSecondary),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ]),
        ])),
      ]),
    );
  }

  Widget _emptyState(String msg) => Container(padding: const EdgeInsets.symmetric(vertical: 32),
      alignment: Alignment.center, child: Column(children: [
    const Icon(Icons.inbox_rounded, size: 48, color: Color(0xFFCBD5E1)),
    const SizedBox(height: 12),
    Text(msg, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
  ]));

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
