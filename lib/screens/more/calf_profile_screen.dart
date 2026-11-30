// lib/screens/calf_profile_screen.dart
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:calviq/screens/add_calf_screen.dart';
import 'package:calviq/screens/health/add_treatment_screen.dart';
import 'package:calviq/screens/health/report_issue_screen.dart';
import 'package:calviq/services/calf_api_service.dart';
import 'package:calviq/services/cow_operation_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/note_dialog.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io' if (dart.library.html) 'package:universal_io/io.dart' as io;
import '../../../utils/global_farm_data.dart';

class CalfProfileScreen extends StatefulWidget {
  final String calfId;
  const CalfProfileScreen({super.key, required this.calfId});

  @override
  State<CalfProfileScreen> createState() => _CalfProfileScreenState();
}

class _CalfProfileScreenState extends State<CalfProfileScreen> {
  List<Map<String, dynamic>> _healthRecords = [];
  bool _healthLoading = true;

  final GlobalKey _pageKey = GlobalKey();

  String _activeTab = 'overview';
  bool _loading = true;
  Map<String, dynamic>? _calf;

  List<Map<String, dynamic>> _blocks = [];

  // Now 4 tabs exactly like cow profile
  final List<_TabData> _tabs = [
    _TabData(id: 'overview', label: 'Overview', icon: Icons.description),
    _TabData(id: 'milk', label: 'Milk', icon: Icons.water_drop),
    _TabData(id: 'health', label: 'Health', icon: Icons.favorite),
    _TabData(id: 'feed', label: 'Feed', icon: Icons.restaurant),
  ];

  double _responsiveFontSize(double baseSize, BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width > 800) return baseSize * 1.1;
    return baseSize;
  }

  @override
  void initState() {
    super.initState();
    _fetchCalf();
    _fetchBlocks();
    // Milk and feed are not fetched – they will show "Not applicable"
  }

  Future<void> _refresh() async {
    await Future.wait([_fetchCalf(), _fetchBlocks()]);
  }

  Future<void> _fetchBlocks() async {
    try {
      final blocks = await CalfApiService.getBlocks();
      setState(() {
        _blocks = blocks.cast<Map<String, dynamic>>();
        if (_calf != null) {
          _calf!['block'] = _getBlockName(_calf!['block_id']);
        }
      });
    } catch (e) {
      debugPrint("Blocks fetch error: $e");
    }
  }

  String _getBlockName(String? blockId) {
    if (blockId == null || blockId.isEmpty) return 'N/A';
    final block = _blocks.firstWhere(
      (b) => b['id'] == blockId,
      orElse: () => {'block_name': 'No block assigned'},
    );
    return block['block_name'] ?? 'No block assigned';
  }

  Future<void> _fetchCalf() async {
    try {
      final data = await CalfApiService.getCalf(widget.calfId);
      setState(() {
        _calf = _mapCalfData(data);
        _loading = false;
      });
      _fetchHealthRecords();
    } catch (e) {
      setState(() {
        _loading = false;
        _calf = null;
      });
      debugPrint("Calf fetch error: $e");
    }
  }

  Future<void> _fetchHealthRecords() async {
    try {
      if (_calf == null) return;
      final records = await CalfApiService.getHealthRecords(_calf!['tag']);
      records.sort((a, b) {
        final dateA = DateTime.tryParse(a['treatment_date'] ?? '');
        final dateB = DateTime.tryParse(b['treatment_date'] ?? '');
        if (dateA == null || dateB == null) return 0;
        return dateB.compareTo(dateA);
      });
      setState(() {
        _healthRecords = records;
        _healthLoading = false;
      });
    } catch (e) {
      debugPrint("Health records fetch error: $e");
      setState(() => _healthLoading = false);
    }
  }

  Map<String, dynamic> _mapCalfData(Map<String, dynamic> data) {
    String getString(String key) => data[key]?.toString() ?? 'N/A';

    String calculateAge() {
      if (data['birth_date'] != null) {
        try {
          final birth = DateTime.parse(data['birth_date']);
          final now = DateTime.now();
          int months = (now.year - birth.year) * 12 + now.month - birth.month;
          if (months < 0) months = 0;
          if (months < 12) return '$months months';
          final years = months ~/ 12;
          final remMonths = months % 12;
          return remMonths > 0
              ? '$years years $remMonths months'
              : '$years years';
        } catch (e) {
          return data['birth_date'].toString();
        }
      }
      return 'N/A';
    }

    return {
      'id': getString('id'),
      'tag': getString('tag_number'),
      'serial': getString('serial_number'),
      'breed': getString('breed'),
      'age': calculateAge(),
      'gender': getString('gender'),
      'birthDate': data['birth_date'] != null
          ? DateFormat('dd/MM/yyyy').format(DateTime.parse(data['birth_date']))
          : 'N/A',
      'parentCowId': data['parent_cow_id']?.toString() ?? '',
      'parentCowTag': data['parent_cow_tag'] ??
          (data['parent_cow_id'] != null
              ? "Cow ${data['parent_cow_id']}"
              : 'N/A'),
      'block_id': data['block_id']?.toString() ?? '',
      'block': data['block_name'] != null
          ? data['block_name']
          : (data['block_id'] != null ? 'Block ${data['block_id']}' : 'N/A'),
      'isActive': data['is_active'] == true ? 'Yes' : 'No',
      'notes': getString('notes'),
      'createdAt': data['created_at'] != null
          ? DateFormat('dd/MM/yyyy').format(DateTime.parse(data['created_at']))
          : 'N/A',
    };
  }

  // ================= SHARE OPTIONS (identical to cow profile) =================
  void _showShareOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.8,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  color: context.cardColor),
              child: Column(
                children: [
                  Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 16),
                      decoration: BoxDecoration(
                          color: context.borderColor,
                          borderRadius: BorderRadius.circular(2))),
                  Text('Share Calf Profile',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(18, context),
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                  const SizedBox(height: 8),
                  Text('Share details of ${_calf?['tag'] ?? 'Calf'}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          color: context.textSecondary)),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: [
                        _buildShareOption(
                            icon: Icons.picture_as_pdf,
                            label: 'Share as PDF',
                            onTap: () {
                              Navigator.pop(context);
                              _shareAsPDF();
                            }),
                        const SizedBox(height: 12),
                        _buildShareOption(
                            icon: Icons.share,
                            label: 'Share as Image',
                            onTap: () {
                              Navigator.pop(context);
                              _shareAsImage();
                            }),
                        const SizedBox(height: 12),
                        _buildShareOption(
                            icon: Icons.print,
                            label: 'Print Profile',
                            onTap: () {
                              Navigator.pop(context);
                              _printProfile();
                            }),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: context.borderColor)),
                          child: Text('Cancel',
                              style: TextStyle(
                                  color: context.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: _responsiveFontSize(14, context))),
                        )),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildShareOption(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: context.bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.borderColor)),
          child: Row(
            children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: context.infoBgColor,
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: const Color(0xFF3B82F6), size: 20)),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(16, context),
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary)),
              const Spacer(),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: context.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Future<Uint8List> _generatePDF() async {
    if (_calf == null) throw Exception('No calf data available');
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Container(
              alignment: pw.Alignment.center,
              child: pw.Column(children: [
                pw.Text(globalFarmData['farm_name'] ?? 'Farm',
                    style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green800)),
                pw.SizedBox(height: 8),
                pw.Text('Calf Profile Report',
                    style:
                        pw.TextStyle(fontSize: 18, color: PdfColors.grey700)),
                pw.SizedBox(height: 16),
                pw.Divider(),
                pw.SizedBox(height: 16),
              ])),
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8))),
            child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Tag: ${_calf!['tag']}',
                            style: pw.TextStyle(
                                fontSize: 16, fontWeight: pw.FontWeight.bold)),
                        pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: pw.BoxDecoration(
                                color: PdfColors.grey700,
                                borderRadius: const pw.BorderRadius.all(
                                    pw.Radius.circular(12))),
                            child: pw.Text(_calf!['gender'],
                                style: pw.TextStyle(
                                    color: PdfColors.white, fontSize: 10))),
                      ]),
                  pw.SizedBox(height: 8),
                  pw.Text('Breed: ${_calf!['breed']}',
                      style: const pw.TextStyle(fontSize: 12)),
                  pw.Text('Age: ${_calf!['age']}',
                      style: const pw.TextStyle(fontSize: 12)),
                  pw.Text('Block: ${_calf!['block']}',
                      style: const pw.TextStyle(fontSize: 12)),
                ]),
          ),
          pw.SizedBox(height: 24),
          pw.Text('BASIC INFORMATION',
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green700)),
          pw.SizedBox(height: 8),
          _buildPdfDetailTable([
            ['Tag Number', _calf!['tag']],
            ['Serial Number', _calf!['serial']],
            ['Breed', _calf!['breed']],
            ['Gender', _calf!['gender']],
            ['Birth Date', _calf!['birthDate']],
            ['Age', _calf!['age']],
            ['Parent Cow', _calf!['parentCowTag']],
            ['Block', _calf!['block']],
            ['Active', _calf!['isActive']],
          ]),
          pw.SizedBox(height: 16),
          if (_calf!['notes'] != 'N/A' && _calf!['notes'].isNotEmpty) ...[
            pw.Text('NOTES',
                style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green700)),
            pw.SizedBox(height: 8),
            pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300)),
                child: pw.Text(_calf!['notes'])),
          ],
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                    'Generated on: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}',
                    style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500)),
                pw.Text('${globalFarmData['farm_name'] ?? 'Farm'} - Livestock Management System',
                    style: pw.TextStyle(fontSize: 8, color: PdfColors.grey500)),
              ]),
        ],
      ),
    );
    return pdf.save();
  }

  pw.Widget _buildPdfDetailTable(List<List<String>> rows) {
    return pw.Container(
      decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey300),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4))),
      child: pw.Column(
          children: rows
              .map((row) => pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: pw.BoxDecoration(
                        border: pw.Border(
                            bottom: rows.last == row
                                ? pw.BorderSide.none
                                : pw.BorderSide(color: PdfColors.grey300))),
                    child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(row[0],
                              style: pw.TextStyle(
                                  fontSize: 11, color: PdfColors.grey700)),
                          pw.Text(row[1],
                              style: pw.TextStyle(
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold)),
                        ]),
                  ))
              .toList()),
    );
  }

  Future<void> _shareAsPDF() async {
    if (_calf == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final pdfBytes = await _generatePDF();
      if (kIsWeb) {
        await Share.shareXFiles([
          XFile.fromData(pdfBytes,
              mimeType: 'application/pdf',
              name: 'calf_profile_${_calf!['tag']}.pdf')
        ], text: 'Calf Profile - ${_calf!['tag']}');
      } else {
        final tempDir = await getTemporaryDirectory();
        final file =
            io.File('${tempDir.path}/calf_profile_${_calf!['tag']}.pdf');
        await file.writeAsBytes(pdfBytes);
        await Share.shareXFiles([XFile(file.path)],
            text: 'Calf Profile - ${_calf!['tag']}');
      }
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to share PDF: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  Future<void> _shareAsImage() async {
    if (_calf == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      await Future.delayed(const Duration(milliseconds: 100));
      final imageBytes = await _capturePageImage();
      if (kIsWeb) {
        await Share.shareXFiles([
          XFile.fromData(imageBytes,
              mimeType: 'image/png', name: 'calf_profile_${_calf!['tag']}.png')
        ], text: 'Calf Profile - ${_calf!['tag']}');
      } else {
        final tempDir = await getTemporaryDirectory();
        final file =
            io.File('${tempDir.path}/calf_profile_${_calf!['tag']}.png');
        await file.writeAsBytes(imageBytes);
        await Share.shareXFiles([XFile(file.path)],
            text: 'Calf Profile - ${_calf!['tag']}');
      }
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to share image: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  Future<Uint8List> _capturePageImage() async {
    try {
      final boundary =
          _pageKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image =
          await boundary.toImage(pixelRatio: ui.window.devicePixelRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Failed to capture image');
      return byteData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Screenshot error: $e');
      rethrow;
    }
  }

  Future<void> _printProfile() async {
    if (_calf == null) return;
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final pdfBytes = await _generatePDF();
      if (context.mounted) Navigator.pop(context);
      await Printing.layoutPdf(
          onLayout: (format) async => pdfBytes,
          name: 'Calf_Profile_${_calf!['tag']}.pdf');
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Unable to print: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  // ================= MENU OPTIONS =================
  void _showMenuOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.3,
          maxChildSize: 0.8,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  color: context.cardColor),
              child: Column(
                children: [
                  Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(top: 8, bottom: 16),
                      decoration: BoxDecoration(
                          color: context.borderColor,
                          borderRadius: BorderRadius.circular(2))),
                  Text('Calf Options',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(18, context),
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary)),
                  const SizedBox(height: 8),
                  Text('Actions for ${_calf?['tag'] ?? 'Calf'}',
                      style: TextStyle(
                          fontSize: _responsiveFontSize(14, context),
                          color: context.textSecondary)),
                  const SizedBox(height: 24),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      children: [
                        _buildMenuOption(
                            icon: Icons.edit,
                            label: 'Edit Profile',
                            onTap: () {
                              Navigator.pop(context);
                              _editCalfProfile();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.delete,
                            label: 'Delete Calf',
                            color: const Color(0xFFEF4444),
                            onTap: () {
                              Navigator.pop(context);
                              _deleteCalfWithNote();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.block,
                            label: 'Move to Different Block',
                            onTap: () {
                              Navigator.pop(context);
                              _moveToBlockWithNote();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.medical_services,
                            label: 'Add Health Record',
                            onTap: () {
                              Navigator.pop(context);
                              _addHealthRecord();
                            }),
                        const SizedBox(height: 12),
                        _buildMenuOption(
                            icon: Icons.flag,
                            label: 'Report Issue',
                            onTap: () {
                              Navigator.pop(context);
                              _reportIssue();
                            }),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: context.borderColor)),
                          child: Text('Cancel',
                              style: TextStyle(
                                  color: context.textSecondary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: _responsiveFontSize(14, context))),
                        )),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMenuOption(
      {required IconData icon,
      required String label,
      VoidCallback? onTap,
      Color color = const Color(0xFF3B82F6)}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: context.bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.borderColor)),
          child: Row(
            children: [
              Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 20)),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(16, context),
                      fontWeight: FontWeight.w600,
                      color: color == const Color(0xFFEF4444)
                          ? color
                          : context.textPrimary)),
              const Spacer(),
              Icon(Icons.arrow_forward_ios,
                  size: 16, color: context.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  void _editCalfProfile() {
    if (_calf == null) return;
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddCalfScreen(
          editCalfId: widget.calfId,
          editData: Map<String, dynamic>.from(_calf!),
        ),
      ),
    ).then((updated) {
      if (updated == true && mounted) _fetchCalf();
    });
  }

  void _deleteCalfWithNote() {
    if (_calf == null) return;
    showDialog(
      context: context,
      builder: (context) => NoteDialog(
        title: 'Delete Calf',
        action: 'delete',
        cowTag: _calf!['tag'],
        onConfirm: (note) async {
          Navigator.pop(context);
          bool confirm = await showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Confirm Delete'),
                  content:
                      Text('Are you sure you want to delete ${_calf!['tag']}?'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEF4444)),
                        child: const Text('Delete')),
                  ],
                ),
              ) ??
              false;
          if (confirm) _performDelete(note);
        },
      ),
    );
  }

  Future<void> _performDelete(String note) async {
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      await CalfApiService.deleteCalf(widget.calfId);
      if (note.isNotEmpty) {
        await CowOperationService.logOperationNote({
          'calf_id': widget.calfId,
          'calf_tag': _calf!['tag'],
          'operation_type': 'delete',
          'note': note,
          'timestamp': DateTime.now().toIso8601String()
        });
      }
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('${_calf!['tag']} deleted successfully'),
            backgroundColor: const Color(0xFF10B981)));
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Delete failed: $e'),
            backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  void _moveToBlockWithNote() {
    if (_calf == null || _blocks.isEmpty) return;
    String currentBlockId = _calf!['block_id'] ?? '';
    String selectedBlockId = '';
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final availableBlocks =
              _blocks.where((block) => block['id'] != currentBlockId).toList();
          return AlertDialog(
            title: const Text('Move to Block'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.block, color: Color(0xFF3B82F6), size: 48),
              const SizedBox(height: 16),
              Text('Select new block for ${_calf!['tag']}',
                  style: TextStyle(
                      fontSize: _responsiveFontSize(14, context),
                      color: context.textSecondary)),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedBlockId.isNotEmpty ? selectedBlockId : null,
                hint: const Text('Select a block'),
                decoration: const InputDecoration(
                    labelText: 'Select Block', border: OutlineInputBorder()),
                items: availableBlocks
                    .map<DropdownMenuItem<String>>((block) =>
                        DropdownMenuItem<String>(
                            value: block['id'],
                            child: Text(block['block_name'] ?? 'Unknown')))
                    .toList(),
                onChanged: (value) => setState(() => selectedBlockId = value!),
                validator: (value) => value == null || value.isEmpty
                    ? 'Please select a block'
                    : null,
              ),
              if (availableBlocks.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('No other blocks available',
                        style: TextStyle(
                            color: Colors.red,
                            fontSize: _responsiveFontSize(12, context)))),
            ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: selectedBlockId.isEmpty
                    ? null
                    : () async {
                        Navigator.pop(context);
                        await _performMove(selectedBlockId, '');
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6)),
                child: const Text('Move'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _performMove(String blockId, String note) async {
    try {
      if (!context.mounted) return;
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => const Center(child: CircularProgressIndicator()));
      final selectedBlock = _blocks.firstWhere(
          (block) => block['id'] == blockId,
          orElse: () => {'block_name': 'No block assigned'});
      await CalfApiService.moveCalfToBlock(widget.calfId, blockId);
      if (context.mounted) Navigator.pop(context);
      await _fetchCalf();
      await _fetchBlocks();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '${_calf!['tag']} moved to ${selectedBlock['block_name']} successfully'),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 2)));
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed to move calf: $e'),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 3)));
      }
    }
  }

  void _addHealthRecord() {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => AddTreatmentScreen(
                animalId: widget.calfId, animalType: 'calf'))).then((added) {
      if (added == true) _fetchHealthRecords();
    });
  }

  void _reportIssue() {
    Navigator.push(
        context, MaterialPageRoute(builder: (context) => ReportIssueScreen()));
  }

  // ================= NEW: Milk and Feed Placeholders =================
  Widget _buildMilkContent(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Icon(Icons.water_drop_outlined, size: 48, color: context.textSecondary),
        const SizedBox(height: 16),
        Text('Milk Production Not Applicable',
            style: TextStyle(
                fontSize: _responsiveFontSize(16, context),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        Text(
            'Calves do not produce milk. Milk records are for adult cows only.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: context.textSecondary)),
      ]),
    );
  }

  Widget _buildFeedContent(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
          color: context.cardColor, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Icon(Icons.restaurant, size: 48, color: context.textSecondary),
        const SizedBox(height: 16),
        Text('Feed Records Not Tracked Separately',
            style: TextStyle(
                fontSize: _responsiveFontSize(16, context),
                fontWeight: FontWeight.w600,
                color: context.textPrimary)),
        const SizedBox(height: 8),
        Text(
            'Calf feed consumption is typically managed through the dam or separate feeding schedules.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: _responsiveFontSize(14, context),
                color: context.textSecondary)),
      ]),
    );
  }

  // ================= BUILD =================
  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;
    final horizontalPadding = isDesktop ? 32.0 : 16.0;
    final verticalSpacing = isDesktop ? 24.0 : 16.0;

    if (_loading) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: Center(
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const CircularProgressIndicator(color: Color(0xFF166534)),
          const SizedBox(height: 16),
          Text('Loading calf details...',
              style: TextStyle(
                  fontSize: _responsiveFontSize(16, context),
                  color: context.textSecondary)),
        ])),
      );
    }
    if (_calf == null) {
      return Scaffold(
        backgroundColor: context.bgColor,
        appBar: AppBar(
          leading: IconButton(
              icon: Icon(Icons.arrow_back, color: context.textPrimary),
              onPressed: () => context.pop()),
          title: Text('Calf Profile',
              style: TextStyle(
                  color: context.textPrimary,
                  fontSize: _responsiveFontSize(18, context))),
          backgroundColor: context.surfaceColor,
        ),
        body: Center(
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.error_outline, size: 48, color: Color(0xFFDC2626)),
          const SizedBox(height: 16),
          Text('Calf not found',
              style: TextStyle(
                  fontSize: _responsiveFontSize(18, context),
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 8),
          Text('Unable to load calf details',
              style: TextStyle(
                  color: context.textSecondary,
                  fontSize: _responsiveFontSize(14, context))),
          const SizedBox(height: 24),
          ElevatedButton(
              onPressed: () => context.pop(),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534)),
              child: Text('Go Back',
                  style:
                      TextStyle(fontSize: _responsiveFontSize(14, context)))),
        ])),
      );
    }

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // App bar with share & menu
                Container(
                    color: context.surfaceColor,
                    padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding, vertical: 8),
                    child: Row(children: [
                      SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                              onPressed: () => context.pop(),
                              icon: Icon(Icons.arrow_back,
                                  color: context.textSecondary, size: 20),
                              padding: EdgeInsets.zero)),
                      Expanded(
                          child: Center(
                              child: Text('Calf Profile',
                                  style: TextStyle(
                                      fontSize:
                                          _responsiveFontSize(18, context),
                                      fontWeight: FontWeight.w600,
                                      color: context.textPrimary,
                                      overflow: TextOverflow.ellipsis),
                                  maxLines: 1))),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                            width: 40,
                            height: 40,
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFAFAF9),
                                    borderRadius: BorderRadius.circular(20)),
                                child: IconButton(
                                    onPressed: _showShareOptions,
                                    icon: Icon(Icons.share,
                                        size: 18,
                                        color: context.textSecondary),
                                    padding: EdgeInsets.zero))),
                        const SizedBox(width: 4),
                        SizedBox(
                            width: 40,
                            height: 40,
                            child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFAFAF9),
                                    borderRadius: BorderRadius.circular(20)),
                                child: IconButton(
                                    onPressed: _showMenuOptions,
                                    icon: Icon(Icons.more_vert,
                                        size: 18,
                                        color: context.textSecondary),
                                    padding: EdgeInsets.zero))),
                      ]),
                    ])),
                const Divider(height: 1, color: Color(0xFFE7E5E4)),
                Expanded(
                  child: RepaintBoundary(
                    key: _pageKey,
                    child: RefreshIndicator(
                      onRefresh: _refresh,
                      color: const Color(0xFF166634),
                      child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                          left: horizontalPadding,
                          right: horizontalPadding,
                          top: 16,
                          bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildProfileCard(context),
                          SizedBox(height: verticalSpacing),
                          SizedBox(
                            height: 56,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                  color: context.cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: const Color(0xFFE7E5E4), width: 1),
                                  boxShadow: [
                                    BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 2,
                                        offset: const Offset(0, 1))
                                  ]),
                              child: Row(
                                  children: _tabs
                                      .map((tab) =>
                                          _buildTabButton(tab, context))
                                      .toList()),
                            ),
                          ),
                          SizedBox(height: verticalSpacing),
                          _buildTabContent(context),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 3,
                offset: const Offset(0, 1))
          ]),
      child: Column(
        children: [
          Container(
              height: 4,
              decoration: BoxDecoration(
                  color: _calf!['gender'] == 'Female'
                      ? const Color(0xFFEC4899)
                      : const Color(0xFF3B82F6),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                SizedBox(
                    width: 88,
                    height: 88,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                          color: const Color(0xFFF5F5F4),
                          borderRadius: BorderRadius.circular(44),
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2))
                          ]),
                      child: Center(
                          child: Text(
                              _calf!['tag'].substring(_calf!['tag'].length - 3),
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(22, context),
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFD6D3D1)))),
                    )),
                const SizedBox(height: 14),
                Text(_calf!['tag'],
                    style: TextStyle(
                        fontSize: _responsiveFontSize(22, context),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF292524))),
                const SizedBox(height: 4),
                Text('${_calf!['breed']} • ${_calf!['age']}',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(14, context),
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF78716C))),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: _calf!['gender'] == 'Female'
                                ? context.pinkBgColor
                                : context.infoBgColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: _calf!['gender'] == 'Female'
                                    ? const Color(0xFFFBCFE8)
                                    : context.infoBorderColor,
                                width: 1)),
                        child: Text(_calf!['gender'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(12, context),
                                fontWeight: FontWeight.w700,
                                color: _calf!['gender'] == 'Female'
                                    ? const Color(0xFFBE185D)
                                    : const Color(0xFF1E40AF)))),
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0xFFF5F5F4),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                                color: const Color(0xFFE7E5E4), width: 1)),
                        child: Text(_calf!['block'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(12, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF57534E)))),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.only(top: 14),
                  decoration: const BoxDecoration(
                      border:
                          Border(top: BorderSide(color: Color(0xFFF5F5F4)))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Expanded(
                          child: Column(children: [
                        Text('ACTIVE',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(11, context),
                                fontWeight: FontWeight.w600,
                                color: context.textSecondary,
                                letterSpacing: 0.5)),
                        const SizedBox(height: 4),
                        Icon(
                            _calf!['isActive'] == 'Yes'
                                ? Icons.check_circle
                                : Icons.cancel,
                            color: _calf!['isActive'] == 'Yes'
                                ? const Color(0xFF16A34A)
                                : const Color(0xFFDC2626),
                            size: 24),
                      ])),
                      Container(
                          width: 1, height: 36, color: const Color(0xFFF5F5F4)),
                      Expanded(
                          child: Column(children: [
                        Text('PARENT COW',
                            style: TextStyle(
                                fontSize: _responsiveFontSize(11, context),
                                fontWeight: FontWeight.w600,
                                color: context.textSecondary,
                                letterSpacing: 0.5)),
                        const SizedBox(height: 4),
                        Text(_calf!['parentCowTag'],
                            style: TextStyle(
                                fontSize: _responsiveFontSize(14, context),
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF292524),
                                overflow: TextOverflow.ellipsis)),
                      ])),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(_TabData tab, BuildContext context) {
    final isActive = _activeTab == tab.id;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _activeTab = tab.id),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
                color: isActive ? const Color(0xFF1C1917) : Colors.transparent,
                borderRadius: BorderRadius.circular(8)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(tab.icon,
                  size: 16,
                  color: isActive ? Colors.white : const Color(0xFF78716C)),
              const SizedBox(height: 4),
              Text(tab.label,
                  style: TextStyle(
                      fontSize: _responsiveFontSize(10, context),
                      fontWeight: FontWeight.w700,
                      color:
                          isActive ? Colors.white : const Color(0xFF78716C))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(BuildContext context) {
    switch (_activeTab) {
      case 'overview':
        return _buildOverview(context);
      case 'milk':
        return _buildMilkContent(context);
      case 'health':
        return _buildHealthContent(context);
      case 'feed':
        return _buildFeedContent(context);
      default:
        return Container();
    }
  }

  Widget _buildOverview(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4), width: 1)),
      child: Column(
        children: [
          Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                  color: Color(0xFFFAFAF9),
                  border: Border(bottom: BorderSide(color: Color(0xFFF5F5F4)))),
              child: Row(children: [
                Text('Calf Details',
                    style: TextStyle(
                        fontSize: _responsiveFontSize(15, context),
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary))
              ])),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _buildDetailSection(context,
                    title: 'Basic Information',
                    details: [
                      _buildDetailRow(context, 'Tag Number', _calf!['tag'],
                          showDivider: false),
                      _buildDetailRow(
                          context, 'Serial Number', _calf!['serial']),
                      _buildDetailRow(context, 'Breed', _calf!['breed']),
                      _buildDetailRow(context, 'Gender', _calf!['gender'],
                          isHighlighted: true),
                      _buildDetailRow(
                          context, 'Birth Date', _calf!['birthDate']),
                      _buildDetailRow(context, 'Age', _calf!['age']),
                      _buildDetailRow(context, 'Block', _calf!['block']),
                      _buildDetailRow(
                          context, 'Parent Cow', _calf!['parentCowTag'],
                          isActionable: true,
                          onTap: () =>
                              context.push('/cow/${_calf!['parentCowId']}')),
                      _buildDetailRow(context, 'Status',
                          _calf!['isActive'] == 'Yes' ? 'Active' : 'Inactive',
                          isHighlighted: _calf!['isActive'] != 'Yes'),
                    ]),
                if (_calf!['notes'] != 'N/A' && _calf!['notes'].isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildDetailSection(context, title: 'Notes', details: [
                    _buildNotesRow(context, _calf!['notes']),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailSection(BuildContext context,
      {required String title, required List<Widget> details}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title,
          style: TextStyle(
              fontSize: _responsiveFontSize(13, context),
              fontWeight: FontWeight.w700,
              color: const Color(0xFF15803D),
              letterSpacing: 0.5)),
      const SizedBox(height: 8),
      Container(
          decoration: BoxDecoration(
              color: context.bgColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.borderColor, width: 1)),
          child: Column(children: details)),
    ]);
  }

  Widget _buildDetailRow(BuildContext context, String label, String value,
      {bool isHighlighted = false,
      bool showDivider = true,
      bool isActionable = false,
      VoidCallback? onTap}) {
    return Column(children: [
      InkWell(
        onTap: isActionable ? onTap : null,
        child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                      child: Text(label,
                          style: TextStyle(
                              fontSize: _responsiveFontSize(13, context),
                              color: context.textSecondary,
                              fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis)),
                  Flexible(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(value,
                        style: TextStyle(
                            fontSize: _responsiveFontSize(13, context),
                            fontWeight: FontWeight.w600,
                            color: isHighlighted
                                ? const Color(0xFFDC2626)
                                : (isActionable
                                    ? const Color(0xFF3B82F6)
                                    : context.textPrimary)),
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis),
                    if (isActionable) const SizedBox(width: 4),
                    if (isActionable)
                      Icon(Icons.arrow_forward_ios,
                          size: 12, color: const Color(0xFF94A3B8)),
                  ])),
                ])),
      ),
      if (showDivider)
        Container(
            height: 1,
            color: context.neutralBgColor,
            margin: const EdgeInsets.symmetric(horizontal: 12)),
    ]);
  }

  Widget _buildNotesRow(BuildContext context, String notes) {
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Align(
            alignment: Alignment.centerLeft,
            child: Text(notes,
                style: TextStyle(
                    fontSize: _responsiveFontSize(13, context),
                    color: context.textPrimary,
                    height: 1.5))));
  }

  Widget _buildHealthContent(BuildContext context) {
    if (_healthLoading)
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    if (_healthRecords.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
            color: context.cardColor, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Icon(Icons.medical_services_outlined,
              size: 48, color: context.textSecondary),
          const SizedBox(height: 16),
          Text('No health records found',
              style: TextStyle(
                  fontSize: _responsiveFontSize(16, context),
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary)),
          const SizedBox(height: 8),
          Text('Add a health record to track treatments',
              style: TextStyle(
                  fontSize: _responsiveFontSize(14, context),
                  color: context.textSecondary)),
        ]),
      );
    }
    return Column(
        children: _healthRecords
            .map((record) => Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                      color: context.cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                    color: context.infoBgColor,
                                    borderRadius: BorderRadius.circular(6)),
                                child: Text(
                                    record['treatment_type'] ?? 'Treatment',
                                    style: TextStyle(
                                        fontSize:
                                            _responsiveFontSize(10, context),
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF2563EB)))),
                            const Spacer(),
                            Text(
                                record['treatment_date'] != null
                                    ? DateFormat('dd/MM/yyyy').format(
                                        DateTime.parse(
                                            record['treatment_date']))
                                    : 'N/A',
                                style: TextStyle(
                                    fontSize: _responsiveFontSize(12, context),
                                    color: context.textSecondary)),
                          ]),
                          const SizedBox(height: 12),
                          Text(record['medication_name'] ?? 'Medication',
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(16, context),
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimary)),
                          const SizedBox(height: 4),
                          Text(record['diagnosis'] ?? 'Diagnosis',
                              style: TextStyle(
                                  fontSize: _responsiveFontSize(14, context),
                                  color: context.textSecondary)),
                          const SizedBox(height: 12),
                          Row(children: [
                            Icon(Icons.medical_services,
                                size: 14, color: const Color(0xFF9CA3AF)),
                            const SizedBox(width: 4),
                            Flexible(child: Text(
                                '${record['dosage'] ?? 'N/A'} • ${record['administration_route'] ?? 'N/A'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: _responsiveFontSize(12, context),
                                    color: const Color(0xFF9CA3AF)))),
                          ]),
                        ]),
                  ),
                ))
            .toList());
  }
}

class _TabData {
  final String id;
  final String label;
  final IconData icon;
  _TabData({required this.id, required this.label, required this.icon});
}
