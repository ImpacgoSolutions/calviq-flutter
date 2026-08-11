import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../../services/report_service.dart';

class StaffReportScreen extends StatefulWidget {
  const StaffReportScreen({super.key});
  @override
  State<StaffReportScreen> createState() => _StaffReportScreenState();
}

class _StaffReportScreenState extends State<StaffReportScreen> {
  bool _isLoading = true;
  Map<String, dynamic> _reportData = {};

  static const _slate = Color(0xFF64748B);
  static const _darkSlate = Color(0xFF334155);

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await ReportService.fetchStaffReport();
      if (mounted) setState(() => _reportData = res);
    } catch (e) {
      if (mounted) _showSnack('Unable to load report — check connection');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List _getStaffList() =>
      _reportData['staff_list'] ?? _reportData['data'] ?? _reportData['staff'] ?? [];

  Future<void> _shareReport() async {
    final pdf = pw.Document();
    final summary = _reportData['summary'] ?? {};
    final staffList = _getStaffList();

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(20),
      build: (ctx) => [
        pw.Center(
            child: pw.Text('Staff Report',
                style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold))),
        pw.SizedBox(height: 6),
        pw.Center(
            child: pw.Text(
                'Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}',
                style: pw.TextStyle(fontSize: 12, color: PdfColor.fromInt(0xFF666666)))),
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColor.fromInt(0xFFE0E0E0)),
              borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            _ps('Total Staff', summary['total_staff']?.toString() ?? '0'),
            _ps('Active', summary['active_staff']?.toString() ?? '0'),
            _ps('Inactive', summary['inactive_staff']?.toString() ?? '0'),
            _ps('Retention', summary['retention_rate']?.toString() ?? '0%'),
          ]),
        ),
        pw.SizedBox(height: 20),
        pw.Text('Staff Details',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFBDBDBD)),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(2.5),
            2: const pw.FlexColumnWidth(1.2),
            3: const pw.FlexColumnWidth(1.2),
            4: const pw.FlexColumnWidth(1.5),
            5: const pw.FlexColumnWidth(1.5),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
              children: ['Username', 'Email', 'Role', 'Status', 'Joined', 'Tenure']
                  .map((h) => _pc(h, isHeader: true))
                  .toList(),
            ),
            ...staffList.asMap().entries.map((e) {
              final staff = e.value;
              final isEven = e.key % 2 == 0;
              return pw.TableRow(
                decoration: pw.BoxDecoration(
                    color: isEven
                        ? PdfColor.fromInt(0xFFFFFFFF)
                        : PdfColor.fromInt(0xFFFAFAFA)),
                children: [
                  _pc(staff['username'] ?? '-'),
                  _pc(staff['email'] ?? '-'),
                  _pc(staff['role'] ?? '-'),
                  _pc(staff['is_active'] == true ? 'Active' : 'Inactive'),
                  _pc(staff['created_at'] != null
                      ? DateFormat('dd MMM yyyy')
                          .format(DateTime.parse(staff['created_at']))
                      : '-'),
                  _pc(staff['tenure_status'] ?? '-'),
                ],
              );
            }),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Align(
          alignment: pw.Alignment.bottomRight,
          child: pw.Text('DFMS System',
              style: pw.TextStyle(fontSize: 8, color: PdfColor.fromInt(0xFF999999))),
        ),
      ],
    ));

    await Printing.sharePdf(
        bytes: await pdf.save(),
        filename:
            'staff_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
  }

  pw.Widget _ps(String t, String v) => pw.Container(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Column(children: [
        pw.Text(t, style: pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 4),
        pw.Text(v, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      ]));

  pw.Widget _pc(String text,
          {bool isHeader = false, pw.Alignment align = pw.Alignment.centerLeft}) =>
      pw.Container(
          padding: const pw.EdgeInsets.all(6),
          alignment: align,
          child: pw.Text(text,
              style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight:
                      isHeader ? pw.FontWeight.bold : pw.FontWeight.normal)));

  @override
  Widget build(BuildContext context) {
    final summary = _reportData['summary'] ?? {};
    final staffList = _getStaffList();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: CustomScrollView(slivers: [
        // ── Premium Header ──────────────────────────────────────────────
        SliverAppBar(
          expandedHeight: 180,
          pinned: true,
          backgroundColor: _darkSlate,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
              onPressed: _shareReport,
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: _loadReport,
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF64748B), Color(0xFF334155)]),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Icon(Icons.people_rounded,
                          color: Colors.white70, size: 28),
                      const SizedBox(height: 8),
                      const Text('Staff Report',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                          'Generated ${DateFormat('dd MMM yyyy').format(DateTime.now())}',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        if (_isLoading)
          const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: _slate)))
        else
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Stats Row 1 ──────────────────────────────────────
                  Row(children: [
                    _statCard(
                        'Total Staff',
                        summary['total_staff']?.toString() ?? '0',
                        Icons.people_rounded,
                        _slate,
                        const Color(0xFFF8FAFC)),
                    const SizedBox(width: 10),
                    _statCard(
                        'Active',
                        summary['active_staff']?.toString() ?? '0',
                        Icons.check_circle_rounded,
                        const Color(0xFF10B981),
                        const Color(0xFFF0FDF4)),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    _statCard(
                        'Inactive',
                        summary['inactive_staff']?.toString() ?? '0',
                        Icons.cancel_rounded,
                        const Color(0xFFEF4444),
                        const Color(0xFFFEF2F2)),
                    const SizedBox(width: 10),
                    _statCard(
                        'Retention Rate',
                        summary['retention_rate']?.toString() ?? '—',
                        Icons.trending_up_rounded,
                        const Color(0xFF3B82F6),
                        const Color(0xFFEFF6FF)),
                  ]),
                  const SizedBox(height: 24),

                  // ── Staff Table Header ───────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('TEAM MEMBERS',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.8)),
                      Text('${staffList.length} members',
                          style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8))),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (staffList.isEmpty)
                    _emptyState('No staff members found')
                  else
                    ...staffList.map((staff) => _staffCard(staff)),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
      ]),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2))
            ]),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: color)),
                  Text(title,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF64748B))),
                ]),
          ),
        ]),
      ),
    );
  }

  Widget _staffCard(Map staff) {
    final isActive = staff['is_active'] == true;
    final role = staff['role'] as String? ?? 'Staff';
    final roleColor = role.toLowerCase() == 'admin'
        ? const Color(0xFF8B5CF6)
        : const Color(0xFF3B82F6);
    final roleBg = role.toLowerCase() == 'admin'
        ? const Color(0xFFF5F3FF)
        : const Color(0xFFEFF6FF);

    String joinedDate = '—';
    if (staff['created_at'] != null) {
      try {
        joinedDate = DateFormat('dd MMM yyyy')
            .format(DateTime.parse(staff['created_at']));
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 6,
                offset: const Offset(0, 2))
          ]),
      child: Row(children: [
        // Avatar
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isActive
                      ? [const Color(0xFF10B981), const Color(0xFF047857)]
                      : [const Color(0xFF94A3B8), const Color(0xFF64748B)]),
              borderRadius: BorderRadius.circular(12)),
          child: Center(
            child: Text(
              (staff['username'] ?? 'S').substring(0, 1).toUpperCase(),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Info
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(staff['username'] ?? 'Unknown',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: Color(0xFF0F172A))),
              ),
              // Active badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFF0FDF4)
                        : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(6)),
                child: Text(
                  isActive ? 'Active' : 'Inactive',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isActive
                          ? const Color(0xFF10B981)
                          : const Color(0xFFEF4444)),
                ),
              ),
            ]),
            const SizedBox(height: 3),
            Text(staff['email'] ?? '—',
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF64748B))),
            const SizedBox(height: 6),
            Row(children: [
              // Role chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                    color: roleBg, borderRadius: BorderRadius.circular(6)),
                child: Text(role,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: roleColor)),
              ),
              const SizedBox(width: 8),
              // Joined
              Icon(Icons.calendar_today_rounded,
                  size: 11, color: Colors.grey[400]),
              const SizedBox(width: 3),
              Text(joinedDate,
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF94A3B8))),
              if (staff['tenure_status'] != null) ...[
                const SizedBox(width: 8),
                Text('· ${staff['tenure_status']}',
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF94A3B8))),
              ],
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _emptyState(String msg) => Container(
        padding: const EdgeInsets.symmetric(vertical: 48),
        alignment: Alignment.center,
        child: Column(children: [
          const Icon(Icons.people_outline_rounded,
              size: 56, color: Color(0xFFCBD5E1)),
          const SizedBox(height: 12),
          Text(msg,
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadReport,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _slate,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ]),
      );

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}
