import 'package:flutter/material.dart';
import 'package:calviq/widgets/report_truncation_note.dart';
import '../../../widgets/export_sheet.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/custom_date_range_picker.dart';

class InventoryReportDetailScreen extends StatefulWidget {
  const InventoryReportDetailScreen({super.key});
  @override
  State<InventoryReportDetailScreen> createState() =>
      _InventoryReportDetailScreenState();
}

class _InventoryReportDetailScreenState
    extends State<InventoryReportDetailScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;
  final List<String> _filters = ['day', 'week', 'month', 'custom'];

  static const _amber = Color(0xFFF59E0B);
  static const _darkAmber = Color(0xFFB45309);

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  const Color(0xFFB45309),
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
      final res = await ReportService.fetchInventoryReport(
        filter:    _filter,
        startDate: _customStart != null ? DateFormat('yyyy-MM-dd').format(_customStart!) : null,
        endDate:   _customEnd   != null ? DateFormat('yyyy-MM-dd').format(_customEnd!)   : null,
      );
      if (mounted) setState(() => _data = res);
    } catch (e) {
      if (mounted) _showSnack('Unable to load report — check connection');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<FlSpot> _buildChart() {
    final list = _data['data'] ?? [];
    return List.generate(list.length, (i) {
      final val = double.tryParse(list[i]['total_out']?.toString() ?? '0') ?? 0;
      return FlSpot(i.toDouble(), val);
    });
  }

  String _fmt(dynamic v) {
    if (v == null) return '0.0';
    return (double.tryParse(v.toString()) ?? 0).toStringAsFixed(1);
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString().split('T')[0];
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

  Future<void> _sharePDF() async {
    final pdf = pw.Document();
    final summary = _data['summary'] ?? {};
    final rows = _data['data'] ?? [];
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(child: pw.Text('Inventory Movement Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('Period: ${_getDateRange()}',
            style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)),
            borderRadius: pw.BorderRadius.circular(8),
          ),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('Total In', _fmt(summary['total_in'])),
            _ps('Total Out', _fmt(summary['total_out'])),
            _ps('Net Movement', _fmt(summary['net_movement'])),
          ]),
        ),
        pw.SizedBox(height: 20),
        pw.Text('Inventory Movement Details',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(2.5),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(1.5),
            4: const pw.FlexColumnWidth(1.5),
            5: const pw.FlexColumnWidth(1.5),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
              children: [
                _pc('Date', isHeader: true),
                _pc('Item', isHeader: true),
                _pc('Category', isHeader: true),
                _pc('In', isHeader: true, align: pw.Alignment.centerRight),
                _pc('Out', isHeader: true, align: pw.Alignment.centerRight),
                _pc('Stock', isHeader: true, align: pw.Alignment.centerRight),
              ],
            ),
            ...rows.asMap().entries.map((e) => pw.TableRow(
              decoration: pw.BoxDecoration(
                  color: e.key % 2 == 0 ? PdfColor.fromInt(0xFFFFFFFF) : PdfColor.fromInt(0xFFFAFAFA)),
              children: [
                _pc(_fmtDate(e.value['date'])),
                _pc(e.value['item_name'] ?? '-'),
                _pc(e.value['category'] ?? '-'),
                _pc(_fmt(e.value['total_in']), align: pw.Alignment.centerRight),
                _pc(_fmt(e.value['total_out']), align: pw.Alignment.centerRight),
                _pc(_fmt(e.value['current_stock']), align: pw.Alignment.centerRight),
              ],
            )),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Align(alignment: pw.Alignment.bottomRight,
            child: pw.Text('Generated on: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)))),
      ],
    ));
    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'inventory_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [
        pw.Text(t, style: pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 4),
        pw.Text(v, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      ]));

  pw.Widget _pc(String text, {bool isHeader = false, pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Container(
          padding: const pw.EdgeInsets.all(6),
          alignment: align,
          child: pw.Text(text,
              style: pw.TextStyle(
                  fontSize: 10, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['inventory_movements'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _data['summary'] ?? {};
    final list = _data['data'] ?? [];
    final net = double.tryParse(summary['net_movement']?.toString() ?? '0') ?? 0;

    return Scaffold(
      backgroundColor: context.bgColor,
      body: RefreshIndicator(
        onRefresh: _loadReport,
        color: const Color(0xFF166634),
        child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            backgroundColor: _darkAmber,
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
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF59E0B), Color(0xFFB45309)]),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Icon(Icons.inventory_2_rounded, color: Colors.white70, size: 28),
                        const SizedBox(height: 8),
                        const Text('Inventory Report',
                            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(_getDateRange(),
                            style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(48),
              child: Container(
                color: _darkAmber,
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
                        child: Text(label,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: sel ? _darkAmber : Colors.white)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          if (_isLoading)
            const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator(color: _amber)))
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Stat Cards
                    Row(children: [
                      _statCard('Total In', _fmt(summary['total_in']), 'Units',
                          Icons.arrow_downward_rounded, const Color(0xFF10B981), context.successBgColor),
                      const SizedBox(width: 10),
                      _statCard('Total Out', _fmt(summary['total_out']), 'Units',
                          Icons.arrow_upward_rounded, const Color(0xFFEF4444), context.errorBgColor),
                    ]),
                    const SizedBox(height: 10),
                    _wideStatCard(
                      'Net Movement',
                      _fmt(summary['net_movement']),
                      'Units',
                      net >= 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                      net >= 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      net >= 0 ? context.successBgColor : context.errorBgColor,
                    ),
                    const SizedBox(height: 24),

                    // Chart
                    Text('STOCK MOVEMENT TREND',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    Container(
                      height: 200,
                      padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
                      decoration: BoxDecoration(
                          color: context.cardColor,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                      child: _buildChart().isEmpty
                          ? _emptyChart()
                          : LineChart(LineChartData(
                              minY: 0,
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) =>
                                    FlLine(color: context.neutralBgColor, strokeWidth: 1),
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _buildChart(),
                                  isCurved: true,
                                  barWidth: 3,
                                  color: _amber,
                                  dotData: FlDotData(show: false),
                                  belowBarData: BarAreaData(show: true, color: _amber.withOpacity(0.08)),
                                ),
                              ],
                            )),
                    ),
                    const SizedBox(height: 24),

                    // List
                    Text('INVENTORY MOVEMENTS',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800,
                            color: context.textSecondary, letterSpacing: 0.8)),
                    const SizedBox(height: 10),
                    if (list.isEmpty)
                      _emptyState('No inventory movements found'),
                    if (_data['detail_truncated'] == true)
                      ReportTruncationNote(
                        shown: (list as List).length,
                        total: _data['detail_total'],
                        onExport: _export,
                      ),
                  ],
                ),
              ),
            ),
            // Rows are built as they scroll into view (a year can hold
            // thousands of item-days); same row widget as before.
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              sliver: SliverList.builder(
                itemCount: (list as List).length,
                itemBuilder: (context, i) => _inventoryRow(list[i]),
              ),
            ),
          ],
        ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value, String unit, IconData icon, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
            Text(title, style: TextStyle(fontSize: 11, color: context.textSecondary)),
          ])),
        ]),
      ),
    );
  }

  Widget _wideStatCard(String title, String value, String unit, IconData icon, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          Text(title, style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ]),
      ]),
    );
  }

  Widget _inventoryRow(Map r) {
    final totalOut = double.tryParse(r['total_out']?.toString() ?? '0') ?? 0;
    final stock = double.tryParse(r['current_stock']?.toString() ?? '0') ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.inventory_2_rounded, color: Color(0xFFF59E0B), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r['item_name'] ?? 'Unknown',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimary)),
          const SizedBox(height: 2),
          Text('${r['category'] ?? '—'} · ${_fmtDate(r['date'])}',
              style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ])),
        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Out: ${totalOut.toStringAsFixed(0)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFFEF4444))),
          Text('Stock: ${stock.toStringAsFixed(0)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ])),
      ]),
    );
  }

  Widget _emptyChart() => const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.bar_chart_rounded, size: 40, color: Color(0xFFCBD5E1)),
    SizedBox(height: 8),
    Text('No chart data', style: TextStyle(color: Color(0xFF94A3B8))),
  ]));

  Widget _emptyState(String msg) => Container(
    padding: const EdgeInsets.symmetric(vertical: 32),
    alignment: Alignment.center,
    child: Column(children: [
      const Icon(Icons.inbox_rounded, size: 48, color: Color(0xFFCBD5E1)),
      const SizedBox(height: 12),
      Text(msg, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
    ]),
  );

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
