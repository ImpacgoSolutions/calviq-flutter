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
import '../../../widgets/empty_state.dart';

class TreatmentReportScreen extends StatefulWidget {
  const TreatmentReportScreen({super.key});

  @override
  State<TreatmentReportScreen> createState() => _TreatmentReportScreenState();
}

class _TreatmentReportScreenState extends State<TreatmentReportScreen> {
  String _filter = 'month';
  bool _isLoading = true;
  Map<String, dynamic> _data = {};
  DateTime? _customStart;
  DateTime? _customEnd;

  final List<String> _filters = ['day', 'week', 'month', 'custom'];

  @override
  void initState() { super.initState(); _loadReport(); }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showCustomDateRangePicker(
      context,
      initialStart: _customStart ?? now.subtract(const Duration(days: 30)),
      initialEnd:   _customEnd   ?? now,
      accentColor:  const Color(0xFF047857),
    );
    if (range != null) {
      setState(() { _filter = 'custom'; _customStart = range.start; _customEnd = range.end; });
      _loadReport();
    }
  }

  // ================= API =================
  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ReportService.fetchTreatmentReport(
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

  // ================= CHART DATA =================
  List<BarChartGroupData> _buildChartData() {
    final dailyData = _data['daily_data'] ?? [];
    if (dailyData.isEmpty) return [];

    return List.generate(dailyData.length, (index) {
      final day = dailyData[index];
      final count = double.tryParse(day['count']?.toString() ?? '0') ?? 0;
      return BarChartGroupData(
        x: index,
        barRods: [BarChartRodData(toY: count, color: Colors.blue, width: 12)],
      );
    });
  }

  // ================= PDF SHARE =================
  Future<void> _shareReport() async {
    final pdfDoc = pw.Document();

    final summary = _data['summary'] ?? {};
    final treatments = _data['data'] ?? [];
    final dateRange = _getDateRange();

    pdfDoc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(20),
        build: (context) => [
          // Header
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  "Treatment Report",
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  "Period: $dateRange",
                  style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)),
                ),
              ),
              pw.SizedBox(height: 20),
            ],
          ),
          // Summary Cards row 1
          pw.Container(
            padding: pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                _pdfSummaryCard("Total Treatments", summary['total_treatments']?.toString() ?? '0'),
                _pdfSummaryCard("Treated Cows", summary['treated_cows']?.toString() ?? '0'),
                _pdfSummaryCard("Unique Meds", summary['unique_medications']?.toString() ?? '0'),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          // row 2
          pw.Container(
            padding: pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                _pdfSummaryCard("Follow‑ups Required", summary['followup_required']?.toString() ?? '0'),
                _pdfSummaryCard("Scheduled Follow‑ups", summary['scheduled_followups']?.toString() ?? '0'),
                _pdfSummaryCard("Avg Span (days)", summary['avg_treatment_span']?.toString() ?? '0'),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Table
          pw.Text("Recent Treatments", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.5),
              1: const pw.FlexColumnWidth(1.5),
              2: const pw.FlexColumnWidth(1.5),
              3: const pw.FlexColumnWidth(2),
              4: const pw.FlexColumnWidth(1),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
                children: [
                  _pdfCell("Date", isHeader: true),
                  _pdfCell("Cow Tag", isHeader: true),
                  _pdfCell("Treatment Type", isHeader: true),
                  _pdfCell("Medication", isHeader: true),
                  _pdfCell("Follow‑up", isHeader: true, alignment: pw.Alignment.center),
                ],
              ),
              ...treatments.asMap().entries.map((entry) {
                final t = entry.value;
                final isEven = entry.key % 2 == 0;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: isEven ? PdfColor.fromInt(0xFFFFFFFF) : PdfColor.fromInt(0xFFFAFAFA),
                  ),
                  children: [
                    _pdfCell(_formatDate(t['treatment_date'])),
                    _pdfCell(t['cow_tag'] ?? '-'),
                    _pdfCell(t['treatment_type'] ?? '-'),
                    _pdfCell(t['medication_name'] ?? '-'),
                    _pdfCell(
                      t['requires_followup'] == true ? "Yes" : "No",
                      alignment: pw.Alignment.center,
                    ),
                  ],
                );
              }),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Align(
            alignment: pw.Alignment.bottomRight,
            child: pw.Text(
              "Generated on: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}",
              style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)),
            ),
          ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await pdfDoc.save(),
      filename: "treatment_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf",
    );
  }

  pw.Widget _pdfSummaryCard(String title, String value) {
    return pw.Container(
      padding: pw.EdgeInsets.all(8),
      child: pw.Column(
        children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 4),
          pw.Text(_sanitizeText(value), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  pw.Widget _pdfCell(String text, {bool isHeader = false, pw.Alignment alignment = pw.Alignment.centerLeft}) {
    final sanitized = _sanitizeText(text);
    return pw.Container(
      padding: pw.EdgeInsets.all(6),
      alignment: alignment,
      child: pw.Text(
        sanitized,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  String _sanitizeText(String text) => text.replaceAll('‑', '-');

  // ================= UI =================
  // Export (Excel / CSV) with the period currently shown.
  void _export() {
    final range = exportRangeForFilter(_filter, _customStart, _customEnd);
    showExportSheet(context,
      reportTypes: const ['treatments'],
      start: range.start, end: range.end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _data['summary'] ?? {};
    final treatments = _data['data'] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text("Treatment Report"),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Export',
            onPressed: _export,
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _shareReport,
          )
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              ..._filters.map((f) => Padding(
                padding: const EdgeInsets.all(4),
                child: ChoiceChip(
                  label: Text(f.toUpperCase()),
                  selected: _filter == f && _customStart == null,
                  onSelected: (_) { setState(() { _filter = f; _customStart = null; _customEnd = null; }); _loadReport(); },
                ),
              )),
              Padding(
                padding: const EdgeInsets.all(4),
                child: GestureDetector(
                  onTap: _pickRange,
                  child: Chip(
                    avatar: const Icon(Icons.date_range, size: 16),
                    label: Text(_filter == 'custom' && _customStart != null
                      ? '${DateFormat('d MMM').format(_customStart!)}–${DateFormat('d MMM').format(_customEnd!)}'
                      : 'CUSTOM'),
                    backgroundColor: _filter == 'custom' ? Theme.of(context).colorScheme.primary : null,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadReport,
              color: const Color(0xFF166634),
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Summary Cards (two rows)
                  Row(
                    children: [
                      _card("Total Treatments", summary['total_treatments']),
                      _card("Treated Cows", summary['treated_cows']),
                      _card("Unique Meds", summary['unique_medications']),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _card("Follow‑ups Required", summary['followup_required']),
                      _card("Scheduled Follow‑ups", summary['scheduled_followups']),
                      _card("Avg Span (days)", summary['avg_treatment_span']),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Chart
                  Container(
                    height: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: _box(context),
                    child: _data['daily_data'] == null || (_data['daily_data'] as List).isEmpty
                        ? const Center(child: Text("No data available"))
                        : BarChart(
                            BarChartData(
                              barGroups: _buildChartData(),
                              borderData: FlBorderData(show: false),
                              gridData: FlGridData(show: true),
                              titlesData: FlTitlesData(show: false),
                            ),
                          ),
                  ),
                  const SizedBox(height: 20),

                  // List
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text("Recent Treatments", style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 10),
                  if (treatments.isEmpty)
                    const EmptyStateWidget(
                      icon: Icons.medical_services_outlined,
                      title: 'No Treatment Data',
                      subtitle: 'Treatment frequency and outcome statistics will appear here.',
                    )
                  else
                    ...treatments.map((t) => Card(
                          child: ListTile(
                            leading: Icon(_getIconForTreatmentType(t['treatment_type'] ?? '')),
                            title: Text(t['medication_name'] ?? ''),
                            subtitle: Text('${t['cow_tag'] ?? ''} • ${t['treatment_type'] ?? ''}'),
                            trailing: Text(_formatDate(t['treatment_date'])),
                          ),
                        )),
                ],
              ),
            ),
            ),
    );
  }

  // ================= HELPERS =================
  IconData _getIconForTreatmentType(String type) {
    switch (type.toLowerCase()) {
      case 'vaccination': return Icons.vaccines;
      case 'medication': return Icons.medication;
      case 'surgery': return Icons.medical_services;
      case 'checkup': return Icons.health_and_safety;
      case 'emergency': return Icons.emergency;
      default: return Icons.local_hospital;
    }
  }

  Widget _card(String title, dynamic value) {
    final val = value?.toString() ?? '0';
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(12),
        decoration: _box(context),
        child: Column(
          children: [
            Text(title),
            const SizedBox(height: 6),
            Text(val, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  BoxDecoration _box(BuildContext context) => BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 8)],
      );

  String _formatDate(dynamic dateStr) {
    if (dateStr == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(dateStr.toString()));
    } catch (e) {
      return dateStr.toString().split('T')[0];
    }
  }

  String _getDateRange() {
    final now = DateTime.now();
    switch (_filter) {
      case 'day': return DateFormat('dd MMM yyyy').format(now);
      case 'week':
        final start = now.subtract(Duration(days: now.weekday - 1));
        final end = start.add(const Duration(days: 6));
        return "${DateFormat('dd MMM').format(start)} - ${DateFormat('dd MMM yyyy').format(end)}";
      default: return DateFormat('MMMM yyyy').format(now);
    }
  }

  void _showSnack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
