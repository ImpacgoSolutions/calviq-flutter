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

class FeedReportScreen extends StatefulWidget {
  const FeedReportScreen({super.key});
  @override
  State<FeedReportScreen> createState() => _FeedReportScreenState();
}

class _FeedReportScreenState extends State<FeedReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  static const _lime     = Color(0xFF65A30D);
  static const _darkLime = Color(0xFF4D7C0F);
  static const _amber    = Color(0xFFF59E0B);

  final List<String> _filters = ['day', 'week', 'month', 'custom'];

  @override
  void initState() { super.initState(); _loadReport(); }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  _darkLime,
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
      final res = await ReportService.fetchFeedReport(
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
      default:     return DateFormat('MMMM yyyy').format(now);
    }
  }

  double _d(dynamic v) => double.tryParse(v?.toString() ?? '0') ?? 0;
  int    _i(dynamic v) => int.tryParse(v?.toString() ?? '0') ?? 0;

  String _fmtKg(dynamic v) {
    final d = _d(v);
    if (d >= 1000) return '${(d / 1000).toStringAsFixed(1)}t';
    return '${d.toStringAsFixed(1)} kg';
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString().split('T')[0]; }
  }

  // ── Line chart (daily total) ──────────────────────────────────────────────

  List<FlSpot> _buildSpots() {
    final daily = (_data['daily_data'] as List?) ?? [];
    if (daily.isEmpty) return [];
    return List.generate(daily.length, (i) =>
        FlSpot(i.toDouble(), _d(daily[i]['total_qty'])));
  }

  // ── Bar chart (type breakdown) ────────────────────────────────────────────

  static const _typeColors = [
    Color(0xFF22C55E), Color(0xFF16A34A), Color(0xFFEAB308),
    Color(0xFF3B82F6), Color(0xFF8B5CF6), Color(0xFFF59E0B),
    Color(0xFFEC4899), Color(0xFF14B8A6), Color(0xFFEF4444),
  ];

  // ── PDF Export ─────────────────────────────────────────────────────────────

  Future<void> _sharePDF() async {
    final pdf     = pw.Document();
    final summary = (_data['summary']        as Map?) ?? {};
    final types   = (_data['type_breakdown'] as List?) ?? [];
    final items   = (_data['item_breakdown'] as List?) ?? [];

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(child: pw.Text('Feed Consumption Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('Period: ${_getDateRange()}',
            style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('Total Feed',   _fmtKg(summary['total_feed'])),
            _ps('Daily Avg',    _fmtKg(summary['avg_daily_kg'])),
            _ps('Days Logged',  '${summary['total_entries'] ?? 0}'),
            _ps('Cows Fed',     '${summary['total_cows_fed'] ?? 0}'),
          ]),
        ),
        pw.SizedBox(height: 20),
        if (types.isNotEmpty) ...[
          pw.Text('Feed Type Breakdown', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
                children: ['Feed Type', 'Quantity (kg)'].map((h) => _pc(h, isHeader: true)).toList()),
              ...types.map((t) => pw.TableRow(children: [
                _pc(t['type'] ?? '-'),
                _pc(_fmtKg(t['qty'])),
              ])),
            ],
          ),
          pw.SizedBox(height: 20),
        ],
        if (items.isNotEmpty) ...[
          pw.Text('Inventory Items Used', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
                children: ['Item', 'Quantity', 'Unit'].map((h) => _pc(h, isHeader: true)).toList()),
              ...items.map((it) => pw.TableRow(children: [
                _pc(it['item_name'] ?? '-'),
                _pc(_d(it['quantity']).toStringAsFixed(2)),
                _pc(it['unit'] ?? '-'),
              ])),
            ],
          ),
          pw.SizedBox(height: 20),
        ],
        pw.Align(alignment: pw.Alignment.bottomRight,
            child: pw.Text('Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)))),
      ],
    ));
    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'feed_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [pw.Text(t, style: pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 4), pw.Text(v, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))]));

  pw.Widget _pc(String text, {bool isHeader = false}) =>
      pw.Container(padding: const pw.EdgeInsets.all(6),
          child: pw.Text(text, style: pw.TextStyle(fontSize: 9, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // ── Build ──────────────────────────────────────────────────────────────────

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['feed_consumption', 'supplements', 'inventory_movements'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_data['summary']        as Map?) ?? {};
    final daily   = (_data['daily_data']     as List?) ?? [];
    final types   = (_data['type_breakdown'] as List?) ?? [];
    final items   = (_data['item_breakdown'] as List?) ?? [];

    final totalFeed  = _d(summary['total_feed']);
    final maxTypeQty = types.isEmpty ? 1.0
        : types.map((t) => _d(t['qty'])).reduce((a, b) => a > b ? a : b).clamp(1.0, double.infinity);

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
            backgroundColor: _darkLime,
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
                      colors: [Color(0xFF65A30D), Color(0xFF4D7C0F)]),
                ),
                child: SafeArea(child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    const Icon(Icons.grass_rounded, color: Colors.white70, size: 28),
                    const SizedBox(height: 8),
                    const Text('Feed Report',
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
                color: _darkLime,
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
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
                            color: sel ? _darkLime : Colors.white)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),

          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _lime)))
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── KPI Cards ───────────────────────────────────────
                    Row(children: [
                      _kpiCard('Total Feed', _fmtKg(summary['total_feed']),
                          Icons.grass_rounded, _lime, context.successBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Daily Avg', _fmtKg(summary['avg_daily_kg']),
                          Icons.today_rounded, _amber, context.amberBgColor),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      _kpiCard('Days Logged', '${_i(summary['total_entries'])}',
                          Icons.calendar_month_rounded, const Color(0xFF3B82F6), context.infoBgColor),
                      const SizedBox(width: 10),
                      _kpiCard('Cows Fed', '${_i(summary['total_cows_fed'])}',
                          Icons.pets_rounded, const Color(0xFF8B5CF6), context.purpleBgColor),
                    ]),
                    if (_d(summary['total_dynamic_feed']) > 0) ...[
                      const SizedBox(height: 10),
                      Row(children: [
                        _kpiCard('Static Feed', _fmtKg(summary['total_static_feed']),
                            Icons.inventory_2_rounded, const Color(0xFF0D9488), context.skyBgColor),
                        const SizedBox(width: 10),
                        _kpiCard('Inventory Feed', _fmtKg(summary['total_dynamic_feed']),
                            Icons.shopping_bag_rounded, const Color(0xFFEC4899), context.pinkBgColor),
                      ]),
                    ],
                    const SizedBox(height: 24),

                    // ── Trend Chart ─────────────────────────────────────
                    Text('DAILY CONSUMPTION TREND',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    Container(
                      height: 190,
                      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                      decoration: BoxDecoration(
                          color: context.cardColor, borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                      child: _buildSpots().isEmpty
                          ? _emptyChart()
                          : LineChart(LineChartData(
                              minY: 0,
                              gridData: FlGridData(show: true, drawVerticalLine: false,
                                  getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                bottomTitles: AxisTitles(sideTitles: SideTitles(
                                  showTitles: daily.length <= 14, reservedSize: 24,
                                  getTitlesWidget: (v, _) {
                                    final i = v.toInt();
                                    if (i < 0 || i >= daily.length) return const SizedBox();
                                    return Padding(padding: const EdgeInsets.only(top: 4),
                                        child: Text(_fmtDate(daily[i]['date']),
                                            style: TextStyle(fontSize: 9, color: context.textSecondary)));
                                  },
                                )),
                                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _buildSpots(), isCurved: true, barWidth: 2.5,
                                  color: _lime, dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(show: true,
                                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                                          colors: [_lime.withOpacity(0.2), _lime.withOpacity(0.01)])),
                                ),
                              ],
                              lineTouchData: LineTouchData(
                                touchTooltipData: LineTouchTooltipData(
                                  getTooltipItems: (spots) => spots.map((s) {
                                    final i = s.x.toInt();
                                    final date = i < daily.length ? _fmtDate(daily[i]['date']) : '';
                                    return LineTooltipItem(
                                      '$date\n${_fmtKg(s.y)}',
                                      TextStyle(color: _lime, fontSize: 11, fontWeight: FontWeight.w600),
                                    );
                                  }).toList(),
                                ),
                              ),
                            )),
                    ),
                    const SizedBox(height: 24),

                    // ── Feed Type Breakdown ──────────────────────────────
                    if (types.isNotEmpty) ...[
                      Text('FEED TYPE BREAKDOWN',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                              color: context.textSecondary, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                            color: context.cardColor, borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)]),
                        child: Column(
                          children: types.asMap().entries.map((entry) {
                            final i   = entry.key;
                            final t   = entry.value;
                            final pct = maxTypeQty > 0 ? (_d(t['qty']) / maxTypeQty) : 0.0;
                            final color = _typeColors[i % _typeColors.length];
                            final isLast = i == types.length - 1;
                            return Padding(
                              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Container(width: 10, height: 10,
                                      decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(t['type'] ?? '',
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary))),
                                  Text(_fmtKg(t['qty']),
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                                  const SizedBox(width: 6),
                                  Text(totalFeed > 0 ? '${(_d(t['qty']) / totalFeed * 100).toStringAsFixed(0)}%' : '0%',
                                      style: TextStyle(fontSize: 11, color: context.textSecondary)),
                                ]),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: pct.toDouble(),
                                    minHeight: 6,
                                    backgroundColor: context.neutralBgColor,
                                    valueColor: AlwaysStoppedAnimation<Color>(color),
                                  ),
                                ),
                              ]),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // ── Inventory Items ──────────────────────────────────
                    if (items.isNotEmpty) ...[
                      Text('INVENTORY ITEMS USED',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800,
                              color: context.textSecondary, letterSpacing: 0.8)),
                      const SizedBox(height: 10),
                      ...items.map((it) => _itemRow(it)),
                    ],

                    if (types.isEmpty && items.isEmpty && daily.isEmpty)
                      _emptyState('No feed data recorded for this period'),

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
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(title, style: TextStyle(fontSize: 11, color: context.textSecondary),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
        ]),
      ),
    );
  }

  Widget _itemRow(Map it) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 40, height: 40,
            decoration: BoxDecoration(color: context.successBgColor, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.shopping_bag_outlined, color: Color(0xFF16A34A), size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Text(it['item_name'] ?? 'Unknown',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: context.textPrimary))),
        Text('${_d(it['quantity']).toStringAsFixed(1)} ${it['unit'] ?? 'kg'}',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _lime)),
      ]),
    );
  }

  Widget _emptyChart() => const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.bar_chart_rounded, size: 40, color: Color(0xFFCBD5E1)),
    SizedBox(height: 8), Text('No chart data', style: TextStyle(color: Color(0xFF94A3B8))),
  ]));

  Widget _emptyState(String msg) => Container(padding: const EdgeInsets.symmetric(vertical: 40),
      alignment: Alignment.center, child: Column(children: [
    const Icon(Icons.grass_rounded, size: 48, color: Color(0xFFCBD5E1)),
    const SizedBox(height: 12),
    Text(msg, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
  ]));

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
