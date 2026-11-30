import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

import '../../../services/auth/api_client.dart';
import 'package:calviq/utils/app_theme.dart';

class CowBlockReportScreen extends StatefulWidget {
  const CowBlockReportScreen({super.key});

  @override
  State<CowBlockReportScreen> createState() => _CowBlockReportScreenState();
}

class _CowBlockReportScreenState extends State<CowBlockReportScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _reportData = {};

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.get('/reports/cows/block-summary');
      if (res is Map<String, dynamic> && mounted) {
        setState(() => _reportData = res);
      }
    } catch (e) {
      if (mounted) _showSnack('Unable to load report — check connection');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ================= LOAD BLOCK COWS =================
  Future<void> _openBlock(String blockId, String blockName) async {
    try {
      final data = await ApiClient.get('/reports/cows/block/$blockId');
      if (data != null) {
        final cows = data is Map ? (data['data'] ?? data) : data;

        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          builder: (_) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.7,
              builder: (_, controller) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        "Cows in $blockName",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(
                      child: cows.isEmpty
                          ? const Center(
                              child: Text("No cows found"),
                            )
                          : ListView.builder(
                              controller: controller,
                              itemCount: cows.length,
                              itemBuilder: (_, i) {
                                final cow = cows[i];
                                return ListTile(
                                  leading:
                                      const Icon(Icons.pets, color: Colors.green),
                                  title: Text(cow['tag_number'] ?? ''),
                                  subtitle: Text(
                                    '${cow['breed'] ?? 'N/A'} • ${cow['status'] ?? ''}',
                                  ),
                                  trailing: Text("Age: ${cow['age'] ?? '-'}"),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      }
    } catch (e) {
      _showSnack("Failed to load cows");
    }
  }

  // ================= PDF SHARE =================
  Future<void> _shareReport() async {
    final pdf = pw.Document();
    final summary = _reportData['summary'] ?? {};
    final blocks = _reportData['data'] ?? [];
    pdf.addPage(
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
                  "Block Summary Report",
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  "Generated on: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}",
                  style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)),
                ),
              ),
              pw.SizedBox(height: 20),
            ],
          ),

          // Summary Cards
          pw.Container(
            padding: pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
              children: [
                _summaryCard(
                  title: "Total Blocks",
                  value: summary['total_blocks']?.toString() ?? '0',
                ),
                _summaryCard(
                  title: "Total Cows",
                  value: summary['total_cows']?.toString() ?? '0',
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Table Title
          pw.Text(
            "Block Details",
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 10),

          // Data Table
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
            columnWidths: {
              0: const pw.FlexColumnWidth(2.5), // Block Name
              1: const pw.FlexColumnWidth(1.5), // Type
              2: const pw.FlexColumnWidth(1.2), // Capacity
              3: const pw.FlexColumnWidth(1.2), // Total Cows
              4: const pw.FlexColumnWidth(1.2), // Healthy
              5: const pw.FlexColumnWidth(1.2), // Sick
              6: const pw.FlexColumnWidth(1.5), // Occupancy
            },
            children: [
              // Header Row
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF5F5F5),
                ),
                children: [
                  _pdfCell("Block Name", isHeader: true, alignment: pw.Alignment.centerLeft),
                  _pdfCell("Type", isHeader: true, alignment: pw.Alignment.centerLeft),
                  _pdfCell("Capacity", isHeader: true, alignment: pw.Alignment.centerRight),
                  _pdfCell("Total Cows", isHeader: true, alignment: pw.Alignment.centerRight),
                  _pdfCell("Healthy", isHeader: true, alignment: pw.Alignment.centerRight),
                  _pdfCell("Sick", isHeader: true, alignment: pw.Alignment.centerRight),
                  _pdfCell("Occupancy %", isHeader: true, alignment: pw.Alignment.centerRight),
                ],
              ),
              // Data Rows
              ...blocks.asMap().entries.map((entry) {
                final index = entry.key;
                final b = entry.value;
                final isEven = index % 2 == 0;

                final total = int.tryParse(b['total_cows'].toString()) ?? 0;
                final capacity = int.tryParse(b['capacity'].toString()) ?? 1;
                final occupancy = ((total / capacity) * 100).clamp(0, 100);

                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: isEven ? PdfColor.fromInt(0xFFFFFFFF) : PdfColor.fromInt(0xFFFAFAFA),
                  ),
                  children: [
                    _pdfCell(
                      b['block_name'] ?? '-',
                      alignment: pw.Alignment.centerLeft,
                    ),
                    _pdfCell(
                      b['block_type'] ?? 'General',
                      alignment: pw.Alignment.centerLeft,
                    ),
                    _pdfCell(
                      b['capacity'].toString(),
                      alignment: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      total.toString(),
                      alignment: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      b['healthy_cows'].toString(),
                      alignment: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      b['sick_cows'].toString(),
                      alignment: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      occupancy.toStringAsFixed(1),
                      alignment: pw.Alignment.centerRight,
                    ),
                  ],
                );
              }).toList(),
              // Total Row
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF5F5F5),
                ),
                children: [
                  _pdfCell("TOTAL", isHeader: true, alignment: pw.Alignment.centerLeft),
                  _pdfCell("", alignment: pw.Alignment.centerLeft),
                  _pdfCell("", alignment: pw.Alignment.centerRight),
                  _pdfCell(
                    summary['total_cows']?.toString() ?? '0',
                    isHeader: true,
                    alignment: pw.Alignment.centerRight,
                  ),
                  _pdfCell("", alignment: pw.Alignment.centerRight),
                  _pdfCell("", alignment: pw.Alignment.centerRight),
                  _pdfCell("", alignment: pw.Alignment.centerRight),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 20),

          // Footer
          pw.Align(
            alignment: pw.Alignment.bottomRight,
            child: pw.Text(
              "Report generated by CFMS System",
              style: const pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999)),
            ),
          ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: "block_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf",
    );
  }

  // Helper: Build a summary card for PDF
  pw.Widget _summaryCard({
    required String title,
    required String value,
  }) {
    return pw.Container(
      padding: pw.EdgeInsets.all(8),
      child: pw.Column(
        children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // Helper: Create a styled PDF table cell
  pw.Widget _pdfCell(
    String text, {
    bool isHeader = false,
    pw.Alignment alignment = pw.Alignment.centerLeft,
  }) {
    return pw.Container(
      padding: pw.EdgeInsets.all(6),
      alignment: alignment,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    final summary = _reportData['summary'] ?? {};
    final blocks = _reportData['data'] ?? [];

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text("Block Report"),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _shareReport,
          ),
        ],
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
                  // ===== SUMMARY =====
                  Row(
                    children: [
                      _card(context, "Blocks", summary['total_blocks'] ?? 0),
                      _card(context, "Cows", summary['total_cows'] ?? 0),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // ===== BLOCK LIST =====
                  ...blocks.map<Widget>((b) {
                    final total =
                        int.tryParse(b['total_cows'].toString()) ?? 0;
                    final healthy = int.tryParse(b['healthy_cows'].toString()) ?? 0;
                    final sick = int.tryParse(b['sick_cows'].toString()) ?? 0;
                    final capacity = int.tryParse(b['capacity'].toString()) ?? 1;
                    final occupancy = (total / capacity * 100).clamp(0, 100);
                    final blockType = b['block_type'] ?? 'General';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: _box(context),
                      child: InkWell(
                        onTap: () => _openBlock(b['block_id'], b['block_name']),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // NAME + CHIP
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      b['block_name'] ?? '',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Chip(
                                    label: Text("$total/$capacity"),
                                    backgroundColor: occupancy > 80
                                        ? Colors.red.shade100
                                        : Colors.green.shade100,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text("Type: $blockType"),
                              Text("Healthy: $healthy | Sick: $sick"),
                              const SizedBox(height: 8),
                              // PROGRESS BAR
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "Occupancy",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      Text(
                                        "${occupancy.toStringAsFixed(1)}%",
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: occupancy > 80 ? Colors.red : Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value: occupancy / 100,
                                    backgroundColor: Colors.grey.shade200,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      occupancy > 80 ? Colors.red : Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            ),
    );
  }

  // ================= HELPERS =================
  Widget _card(BuildContext context, String title, dynamic val) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: const EdgeInsets.all(14),
        decoration: _box(context),
        child: Column(
          children: [
            Text(title),
            const SizedBox(height: 6),
            Text(
              val.toString(),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _box(BuildContext context) {
    return BoxDecoration(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 6,
        ),
      ],
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }
}
