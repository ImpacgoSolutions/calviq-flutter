// lib/screens/health/reports/cow_block_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/cow_report_service.dart';
import 'package:calviq/utils/app_theme.dart';

class CowBlockDetailScreen extends StatefulWidget {
  final String blockId;
  final String blockName;

  const CowBlockDetailScreen({
    super.key,
    required this.blockId,
    required this.blockName,
  });

  @override
  State<CowBlockDetailScreen> createState() => _CowBlockDetailScreenState();
}

class _CowBlockDetailScreenState extends State<CowBlockDetailScreen> {
  bool isLoading = true;
  List cows = [];

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final data = await CowReportService.getCowsByBlock(widget.blockId);

      setState(() {
        cows = data;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to load cows")),
      );
    }
  }

  /// ================= PROFESSIONAL PDF =================

  Future<void> _downloadPDF() async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Preparing PDF..."),
          backgroundColor: Colors.blue,
        ),
      );

      final pdf = pw.Document();
      final now = DateFormat('dd MMM yyyy – hh:mm a').format(DateTime.now());

      pdf.addPage(
        pw.MultiPage(
          margin: const pw.EdgeInsets.all(32),
          build: (context) => [
            /// 🏢 HEADER SECTION
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "CFMS Farm", // Replace with farmName if available
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  "Cow Block Report - ${widget.blockName}",
                  style: const pw.TextStyle(fontSize: 14),
                ),
                pw.Text(
                  "Generated on: $now",
                  style: const pw.TextStyle(fontSize: 12),
                ),
              ],
            ),

            pw.SizedBox(height: 20),
            pw.Divider(),
            pw.SizedBox(height: 20),

            /// 📊 SUMMARY SECTION
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 0.8),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        "Block Name",
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        widget.blockName,
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        "Total Cows",
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        cows.length.toString(),
                        style: const pw.TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 30),

            /// 📋 TABLE HEADER
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 8),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(width: 1.2),
                ),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      "Tag Number",
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      "Breed",
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      "Age",
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      "Status",
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 6),

            /// 📄 TABLE DATA OR EMPTY MESSAGE
            if (cows.isEmpty)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 20),
                alignment: pw.Alignment.center,
                child: pw.Text(
                  "No cows available in this block.",
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              )
            else
              ...cows.map((cow) {
                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 10),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(width: 0.5),
                    ),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Expanded(
                        flex: 3,
                        child: pw.Text(cow["tag_number"] ?? ""),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          cow["breed"] ?? "",
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          cow["age"]?.toString() ?? "",
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          cow["status"] ?? "",
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),

            pw.SizedBox(height: 30),

            /// 📝 FOOTER
            pw.Divider(),
            pw.SizedBox(height: 6),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                "Generated by CFMS System",
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
      );

      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename:
            "Cow_Block_Report_${DateTime.now().millisecondsSinceEpoch}.pdf",
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("PDF Ready"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("PDF Failed"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: Text(widget.blockName),
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            onPressed: _downloadPDF,
          )
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : cows.isEmpty
              ? const Center(
                  child: Text(
                    "No cows available in this block.",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: cows.length,
                  itemBuilder: (_, index) {
                    final cow = cows[index];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.cardColor,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(blurRadius: 5, color: Colors.black12)
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Tag: ${cow["tag_number"]}",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text("Breed: ${cow["breed"] ?? "-"}"),
                          Text("Age: ${cow["age"] ?? "-"}"),
                          Text("Status: ${cow["status"] ?? "-"}"),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}


