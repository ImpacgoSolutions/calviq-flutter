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
import '../../../widgets/empty_state.dart';

class VaccinationReportScreen extends StatefulWidget {
  const VaccinationReportScreen({super.key});
  @override
  State<VaccinationReportScreen> createState() => _VaccinationReportScreenState();
}

class _VaccinationReportScreenState extends State<VaccinationReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;
  final List<String> _filters = ['day', 'week', 'month', 'custom'];

  static const _purple = Color(0xFF8B5CF6);
  static const _darkPurple = Color(0xFF6D28D9);

  @override
  void initState() { super.initState(); _loadReport(); }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  _darkPurple,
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
      final res = await ReportService.fetchVaccinationReport(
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

  List<FlSpot> _buildChartData() {
    final dailyData = _data['daily_data'] ?? [];
    if (dailyData.isEmpty) return [];
    return List.generate(dailyData.length, (i) {
      final count = double.tryParse(dailyData[i]['count']?.toString() ?? '0') ?? 0;
      return FlSpot(i.toDouble(), count);
    });
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'Completed': return const Color(0xFF10B981);
      case 'Scheduled': return const Color(0xFFF59E0B);
      case 'Missed': return const Color(0xFFEF4444);
      case 'Overdue': return const Color(0xFFDC2626);
      default: return const Color(0xFF64748B);
    }
  }

  IconData _statusIcon(String? status) {
    switch (status) {
      case 'Completed': return Icons.check_circle_rounded;
      case 'Scheduled': return Icons.schedule_rounded;
      case 'Missed': return Icons.cancel_rounded;
      case 'Overdue': return Icons.warning_rounded;
      default: return Icons.help_rounded;
    }
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString().split('T')[0]; }
  }

  String _getDateRange() {
    final now = DateTime.now();
    switch (_filter) {
      case 'day': return DateFormat('dd MMM yyyy').format(now);
      case 'week':
        final s = now.subtract(Duration(days: now.weekday - 1));
        return '${DateFormat('dd MMM').format(s)} – ${DateFormat('dd MMM yyyy').format(s.add(const Duration(days: 6)))}';
      default: return DateFormat('MMMM yyyy').format(now);
    }
  }

  Future<void> _shareReport() async {
    final pdf = pw.Document();
    final summary = _data['summary'] ?? {};
    final rows = _data['data'] ?? [];
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(child: pw.Text('Vaccination Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('Period: ${_getDateRange()}',
            style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('Total', summary['total_vaccinations']?.toString() ?? '0'),
            _ps('Completed', summary['completed']?.toString() ?? '0'),
            _ps('Scheduled', summary['scheduled']?.toString() ?? '0'),
            _ps('Missed', summary['missed']?.toString() ?? '0'),
            _ps('Overdue', summary['overdue']?.toString() ?? '0'),
          ]),
        ),
        pw.SizedBox(height: 20),
        pw.Text('Vaccination Records', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
          columnWidths: {
            0: const pw.FlexColumnWidth(1.5),
            1: const pw.FlexColumnWidth(1.5),
            2: const pw.FlexColumnWidth(2),
            3: const pw.FlexColumnWidth(2),
            4: const pw.FlexColumnWidth(1),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
              children: ['Date', 'Animal Tag', 'Vaccine', 'Disease', 'Status']
                  .map((h) => _pc(h, isHeader: true)).toList(),
            ),
            ...rows.take(50).map((r) => pw.TableRow(children: [
              _pc(_fmtDate(r['date'])),
              _pc(r['cow_tag'] ?? '-'),
              _pc(r['vaccine_name'] ?? '-'),
              _pc(r['disease'] ?? '-'),
              _pc(r['status'] ?? '-'),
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
        filename: 'vaccination_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [pw.Text(t, style: pw.TextStyle(fontSize: 10)), pw.SizedBox(height: 4),
        pw.Text(v, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))]));

  pw.Widget _pc(String text, {bool isHeader = false, pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Container(padding: const pw.EdgeInsets.all(6), alignment: align,
          child: pw.Text(text, style: pw.TextStyle(fontSize: 10, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['vaccinations'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _data['summary'] ?? {};
    final rows = _data['data'] ?? [];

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
            backgroundColor: _darkPurple,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              onPressed: () => Navigator.pop(context),
            ),
            actions: [
              IconButton(icon: const Icon(Icons.file_download_outlined, color: Colors.white), tooltip: 'Export', onPressed: _export),
              IconButton(icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white), onPressed: _shareReport),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                      colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)]),
                ),
                child: SafeArea(child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    const Icon(Icons.vaccines_rounded, color: Colors.white70, size: 28),
                    const SizedBox(height: 8),
                    const Text('Vaccination Report',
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
                color: _darkPurple,
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center,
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
                            color: sel ? _darkPurple : Colors.white)),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          if (_isLoading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _purple)))
          else ...[
            SliverToBoxAdapter(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Stats
                Row(children: [
                  _statCard('Total', summary['total_vaccinations']?.toString() ?? '0',
                      Icons.vaccines_rounded, _purple, context.purpleBgColor),
                  const SizedBox(width: 10),
                  _statCard('Completed', summary['completed']?.toString() ?? '0',
                      Icons.check_circle_rounded, const Color(0xFF10B981), context.successBgColor),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  _statCard('Scheduled', summary['scheduled']?.toString() ?? '0',
                      Icons.schedule_rounded, const Color(0xFFF59E0B), const Color(0xFFFFFBEB)),
                  const SizedBox(width: 10),
                  _statCard('Overdue / Missed',
                      '${summary['overdue'] ?? 0} / ${summary['missed'] ?? 0}',
                      Icons.warning_rounded, const Color(0xFFEF4444), context.errorBgColor),
                ]),
                const SizedBox(height: 24),

                // Chart
                Text('VACCINATION TREND', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.textSecondary, letterSpacing: 0.8)),
                const SizedBox(height: 10),
                Container(
                  height: 180,
                  padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
                  decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                  child: _buildChartData().isEmpty
                      ? _emptyChart()
                      : LineChart(LineChartData(
                          minX: 0,
                          maxX: _buildChartData().length <= 1 ? 1.0 : (_buildChartData().length - 1).toDouble(),
                          minY: 0,
                          gridData: FlGridData(show: true, drawVerticalLine: false,
                              getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(show: false),
                          lineBarsData: [LineChartBarData(
                            spots: _buildChartData(), isCurved: true, barWidth: 3, color: _purple,
                            dotData: FlDotData(show: false),
                            belowBarData: BarAreaData(show: true, color: _purple.withOpacity(0.08)),
                          )],
                        )),
                ),
                const SizedBox(height: 24),

                // List
                Text('VACCINATION RECORDS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: context.textSecondary, letterSpacing: 0.8)),
                const SizedBox(height: 10),
                if (rows.isEmpty)
                  const EmptyStateWidget(
                    icon: Icons.vaccines_outlined,
                    title: 'No Vaccination Data',
                    subtitle: 'Vaccination statistics and compliance rates will appear here.',
                  ),
                if (_data['detail_truncated'] == true)
                  ReportTruncationNote(
                    shown: (rows as List).length,
                    total: _data['detail_total'],
                    onExport: _export,
                  ),
              ]),
            )),
            // Record rows are built as they scroll into view (a busy month can
            // hold thousands of rows); same row widget as before.
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              sliver: SliverList.builder(
                itemCount: (rows as List).length,
                itemBuilder: (context, i) => _vaccineRow(rows[i]),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text(title, style: TextStyle(fontSize: 11, color: context.textSecondary)),
        ])),
      ]),
    ));
  }

  Widget _vaccineRow(Map r) {
    final status = r['status'] as String?;
    final color = _statusColor(status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 44, height: 44,
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: Icon(_statusIcon(status), color: color, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r['vaccine_name'] ?? 'Unknown',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: context.textPrimary)),
          const SizedBox(height: 2),
          Text('${r['cow_tag'] ?? '—'} · Block: ${r['block_name'] ?? '—'}',
              style: TextStyle(fontSize: 12, color: context.textSecondary)),
          const SizedBox(height: 2),
          Text('Disease: ${r['disease'] ?? '—'}',
              style: TextStyle(fontSize: 12, color: context.textSecondary)),
        ])),
        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
            child: Text(status ?? '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
          ),
          const SizedBox(height: 4),
          Text(_fmtDate(r['date']),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: context.textSecondary)),
        ])),
      ]),
    );
  }

  Widget _emptyChart() => const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.bar_chart_rounded, size: 40, color: Color(0xFFCBD5E1)),
    SizedBox(height: 8), Text('No chart data', style: TextStyle(color: Color(0xFF94A3B8))),
  ]));

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
