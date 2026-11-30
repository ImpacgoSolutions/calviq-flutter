import 'package:flutter/material.dart';
import '../../../widgets/export_sheet.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';

class AnimalReportScreen extends StatefulWidget {
  const AnimalReportScreen({super.key});
  @override
  State<AnimalReportScreen> createState() => _AnimalReportScreenState();
}

class _AnimalReportScreenState extends State<AnimalReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;
  final List<String> _filters = ['day', 'week', 'month'];

  static const _teal = Color(0xFF0D9488);
  static const _darkTeal = Color(0xFF0F766E);

  @override
  void initState() { super.initState(); _loadReport(); }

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
      _loadReport();
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ReportService.fetchAnimalReport(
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
    final daily = _data['daily_data'] ?? [];
    if (daily.isEmpty) return [];
    return List.generate(daily.length, (i) {
      final v = double.tryParse(daily[i]['count']?.toString() ?? '0') ?? 0;
      return FlSpot(i.toDouble(), v);
    });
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

  Color _statusColor(String? s) {
    switch (s) {
      case 'Lactating': return const Color(0xFF3B82F6);
      case 'Pregnant': return const Color(0xFF8B5CF6);
      case 'Dry': return const Color(0xFF64748B);
      case 'Sick': return const Color(0xFFEF4444);
      case 'Open': return const Color(0xFFF59E0B);
      case 'Calf': return const Color(0xFF10B981);
      default: return const Color(0xFF64748B);
    }
  }

  Future<void> _shareReport() async {
    final pdf = pw.Document();
    final summary = _data['summary'] ?? {};
    final blocks = _data['block_data'] ?? [];
    final recent = _data['recent_additions'] ?? [];
    final insurance = _data['insurance_expiring'] ?? [];

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => [
        // ── Header ──
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('ANIMAL INVENTORY REPORT', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF0D9488))),
            pw.SizedBox(height: 4),
            pw.Text('Reporting Period: ${_getDateRange()}', style: pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF64748B))),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('Etor Dairy Farm', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.Text('Herd Management System', style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF64748B))),
          ]),
        ]),
        pw.Divider(thickness: 1, color: PdfColor.fromInt(0xFFE2E8F0)),
        pw.SizedBox(height: 16),

        // ── Summary Row ──
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF1F5F9), borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('TOTAL ANIMALS', summary['total_animals']?.toString() ?? '0'),
            _ps('TOTAL COWS', summary['total_cows']?.toString() ?? '0'),
            _ps('TOTAL CALVES', summary['total_calves']?.toString() ?? '0'),
            _ps('LACTATING', summary['lactating']?.toString() ?? '0'),
            _ps('PREGNANT', summary['pregnant']?.toString() ?? '0'),
            _ps('SICK', summary['sick']?.toString() ?? '0'),
          ]),
        ),
        pw.SizedBox(height: 24),

        // ── Block Distribution ──
        pw.Text('BLOCK DISTRIBUTION', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF1E293B))),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFCBD5E1)),
          columnWidths: {0: const pw.FlexColumnWidth(2), 1: const pw.FlexColumnWidth(1.5), 2: const pw.FlexColumnWidth(1), 3: const pw.FlexColumnWidth(1), 4: const pw.FlexColumnWidth(1)},
          children: [
            pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAFC)),
                children: ['Block', 'Type', 'Animals', 'Milk', 'Sick'].map((h) => _pc(h, isHeader: true)).toList()),
            ...blocks.map((b) => pw.TableRow(
              children: [
                _pc(b['block_name'] ?? '-'),
                _pc(b['block_type'] ?? '-'),
                _pc(b['cow_count']?.toString() ?? '0', align: pw.Alignment.centerRight),
                _pc(b['lactating']?.toString() ?? '0', align: pw.Alignment.centerRight),
                _pc(b['sick']?.toString() ?? '0', align: pw.Alignment.centerRight),
              ],
            )),
          ],
        ),
        pw.SizedBox(height: 24),

        // ── Recent Additions ──
        if (recent.isNotEmpty) ...[
          pw.Text('RECENT ADDITIONS (Last 30)', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFF1E293B))),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFCBD5E1)),
            columnWidths: {0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(1.5), 2: const pw.FlexColumnWidth(1), 3: const pw.FlexColumnWidth(1.5), 4: const pw.FlexColumnWidth(1.5)},
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF8FAFC)),
                  children: ['Tag', 'Breed', 'Age', 'Status', 'Block'].map((h) => _pc(h, isHeader: true)).toList()),
              ...recent.take(30).map((r) => pw.TableRow(
                children: [
                  _pc(r['tag_number'] ?? '-'),
                  _pc(r['breed'] ?? '-'),
                  _pc('${r['age'] ?? '-'} yrs'),
                  _pc(r['status'] ?? '-'),
                  _pc(r['block_name'] ?? '-'),
                ],
              )),
            ],
          ),
          pw.SizedBox(height: 24),
        ],

        // ── Insurance Expiring ──
        if (insurance.isNotEmpty) ...[
          pw.Text('INSURANCE EXPIRING SOON', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xFFEF4444))),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFCBD5E1)),
            columnWidths: {0: const pw.FlexColumnWidth(1.5), 1: const pw.FlexColumnWidth(2), 2: const pw.FlexColumnWidth(2)},
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFFEF2F2)),
                  children: ['Tag #', 'Expiry Date', 'Insurance Value'].map((h) => _pc(h, isHeader: true)).toList()),
              ...insurance.map((i) => pw.TableRow(
                children: [
                  _pc(i['tag_number'] ?? '-'),
                  _pc(_fmtDate(i['insurance_expiry_date'])),
                  _pc('Rs. ${i['claim_value'] ?? '0'}', align: pw.Alignment.centerRight),
                ],
              )),
            ],
          ),
        ],

        pw.SizedBox(height: 40),
        pw.Divider(thickness: 0.5, color: PdfColor.fromInt(0xFFCBD5E1)),
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('Generated by Etor Dairy Management System', style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF94A3B8))),
          pw.Text('Page 1 of 1', style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF94A3B8))),
        ]),
      ],
    ));

    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: 'animal_report_${DateFormat('yyyyMMdd').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [pw.Text(t, style: pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 4), pw.Text(v, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold))]));

  pw.Widget _pc(String text, {bool isHeader = false, pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Container(padding: const pw.EdgeInsets.all(6), alignment: align,
          child: pw.Text(text, style: pw.TextStyle(fontSize: 10, fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['herd_cows', 'herd_calves', 'animal_timeline'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _data['summary'] ?? {};
    final blockData = _data['block_data'] ?? [];
    final recent = _data['recent_additions'] ?? [];
    final insurance = _data['insurance_expiring'] ?? [];

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: CustomScrollView(slivers: [
        // ── Gradient Header ─────────────────────────────────────────
        SliverAppBar(
          expandedHeight: 180,
          pinned: true,
          backgroundColor: _darkTeal,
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
                    colors: [Color(0xFF0D9488), Color(0xFF0F766E)]),
              ),
              child: SafeArea(child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                  const Icon(Icons.pets_rounded, color: Colors.white70, size: 28),
                  const SizedBox(height: 8),
                  const Text('Animal Report', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(_getDateRange(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
              )),
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Container(
              color: _darkTeal,
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center,
                children: _filters.map((f) {
                  final sel = _filter == f;
                  return GestureDetector(
                    onTap: () => setState(() { _filter = f; _loadReport(); }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? Colors.white : Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(f.toUpperCase(),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sel ? _darkTeal : Colors.white)),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),

        if (_isLoading)
          const SliverFillRemaining(child: Center(child: CircularProgressIndicator(color: _teal)))
        else
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // ── Top Stats ─────────────────────────────────────────
              Row(children: [
                _statCard('Total Animals', summary['total_animals']?.toString() ?? '0',
                    Icons.pets_rounded, _teal, const Color(0xFFF0FDFA)),
                const SizedBox(width: 10),
                _statCard('Total Cows', summary['total_cows']?.toString() ?? '0',
                    Icons.agriculture_rounded, const Color(0xFF3B82F6), const Color(0xFFEFF6FF)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _statCard('Total Calves', summary['total_calves']?.toString() ?? '0',
                    Icons.child_care_rounded, const Color(0xFF10B981), const Color(0xFFF0FDF4)),
                const SizedBox(width: 10),
                _statCard('Lactating', summary['lactating']?.toString() ?? '0',
                    Icons.water_drop_rounded, const Color(0xFF8B5CF6), const Color(0xFFF5F3FF)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _statCard('Pregnant', summary['pregnant']?.toString() ?? '0',
                    Icons.pregnant_woman_rounded, const Color(0xFFF59E0B), const Color(0xFFFFFBEB)),
                const SizedBox(width: 10),
                _statCard('Sick', summary['sick']?.toString() ?? '0',
                    Icons.medical_services_rounded, const Color(0xFFEF4444), const Color(0xFFFEF2F2)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _statCard('Male Calves', summary['male_calves']?.toString() ?? '0',
                    Icons.male_rounded, const Color(0xFF0EA5E9), const Color(0xFFEFF6FF)),
                const SizedBox(width: 10),
                _statCard('Female Calves', summary['female_calves']?.toString() ?? '0',
                    Icons.female_rounded, const Color(0xFFEC4899), const Color(0xFFFDF2F8)),
              ]),
              const SizedBox(height: 24),

              // ── Chart ─────────────────────────────────────────────
              const Text('ANIMAL ADDITIONS TREND', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Container(
                height: 180,
                padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10)]),
                child: _buildChartData().isEmpty
                    ? _emptyChart()
                    : LineChart(LineChartData(
                        minY: 0,
                        gridData: FlGridData(show: true, drawVerticalLine: false,
                            getDrawingHorizontalLine: (_) => FlLine(color: const Color(0xFFF1F5F9), strokeWidth: 1)),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(show: false),
                        lineBarsData: [LineChartBarData(
                          spots: _buildChartData(), isCurved: true, barWidth: 3, color: _teal,
                          dotData: FlDotData(show: false),
                          belowBarData: BarAreaData(show: true, color: _teal.withOpacity(0.08)),
                        )],
                      )),
              ),
              const SizedBox(height: 24),

              // ── Status Overview Pills ──────────────────────────────
              const Text('STATUS OVERVIEW', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final entry in {'Lactating': summary['lactating'], 'Pregnant': summary['pregnant'],
                    'Dry': summary['dry'], 'Sick': summary['sick'], 'Open': summary['open_status']}.entries)
                  _statusPill(entry.key, entry.value?.toString() ?? '0'),
              ]),
              const SizedBox(height: 24),

              // ── Block Distribution ─────────────────────────────────
              const Text('BLOCK DISTRIBUTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8)),
              const SizedBox(height: 10),
              if (blockData.isEmpty)
                _emptyState('No block data available')
              else
                ...blockData.map((b) => _blockRow(b)),
              const SizedBox(height: 24),

              // ── Insurance Expiring ────────────────────────────────
              if (insurance.isNotEmpty) ...[
                Row(children: [
                  const Icon(Icons.warning_rounded, size: 14, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 6),
                  const Text('INSURANCE EXPIRING SOON', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8)),
                ]),
                const SizedBox(height: 10),
                ...insurance.map((ins) => _insuranceRow(ins)),
                const SizedBox(height: 24),
              ],

              // ── Recent Additions ───────────────────────────────────
              const Text('RECENTLY ADDED ANIMALS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF64748B), letterSpacing: 0.8)),
              const SizedBox(height: 10),
              if (recent.isEmpty)
                _emptyState('No animals added in this period')
              else
                ...recent.take(20).map((r) => _animalRow(r)),
              const SizedBox(height: 20),
            ]),
          )),
      ]),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 42, height: 42, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text(title, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        ])),
      ]),
    ));
  }

  Widget _statusPill(String label, String count) {
    final color = _statusColor(label);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
        const SizedBox(width: 6),
        Text(count, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color)),
      ]),
    );
  }

  Widget _blockRow(Map b) {
    final total = int.tryParse(b['cow_count']?.toString() ?? '0') ?? 0;
    final lactating = int.tryParse(b['lactating']?.toString() ?? '0') ?? 0;
    final sick = int.tryParse(b['sick']?.toString() ?? '0') ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 44, height: 44,
          decoration: BoxDecoration(color: const Color(0xFFF0FDFA), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.home_work_rounded, color: _teal, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b['block_name'] ?? 'Unknown',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          Text('Type: ${b['block_type'] ?? '—'}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$total animals',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _teal)),
          const SizedBox(height: 2),
          Text('$lactating Lac · $sick Sick',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        ]),
      ]),
    );
  }

  Widget _animalRow(Map r) {
    final status = r['status'] as String? ?? '';
    final color = _statusColor(status);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 6, offset: const Offset(0, 2))]),
      child: Row(children: [
        Container(width: 44, height: 44,
          decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.pets_rounded, color: _teal, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r['tag_number'] ?? 'Unknown',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          Text('${r['breed'] ?? '—'} · ${r['age'] ?? '-'} yrs · ${r['block_name'] ?? '—'}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
          child: Text(status,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
    );
  }

  Widget _insuranceRow(Map ins) {
    final expiry = _fmtDate(ins['insurance_expiry_date']);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFDE68A))),
      child: Row(children: [
        const Icon(Icons.policy_rounded, color: Color(0xFFF59E0B), size: 20),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ins['tag_number'] ?? '—', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF92400E))),
          Text('${ins['breed'] ?? '—'} · ${ins['block_name'] ?? '—'}',
              style: const TextStyle(fontSize: 11, color: Color(0xFFB45309))),
        ])),
        Text('Exp: $expiry', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
      ]),
    );
  }

  Widget _emptyChart() => const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
    Icon(Icons.bar_chart_rounded, size: 40, color: Color(0xFFCBD5E1)),
    SizedBox(height: 8), Text('No chart data', style: TextStyle(color: Color(0xFF94A3B8))),
  ]));

  Widget _emptyState(String msg) => Container(padding: const EdgeInsets.symmetric(vertical: 32),
      alignment: Alignment.center, child: Column(children: [
    const Icon(Icons.pets_rounded, size: 48, color: Color(0xFFCBD5E1)),
    const SizedBox(height: 12),
    Text(msg, style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
  ]));

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
