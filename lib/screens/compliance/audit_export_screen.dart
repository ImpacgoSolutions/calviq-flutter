import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/compliance_service.dart';
import '../../widgets/export_sheet.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class AuditExportScreen extends StatefulWidget {
  const AuditExportScreen({super.key});
  @override
  State<AuditExportScreen> createState() => _AuditExportScreenState();
}

class _AuditExportScreenState extends State<AuditExportScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  int _days = 90;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    // Only the 10 rows shown per section + exact totals (was every record of the
    // period — several MB on a large farm); full data: the CSV/Excel export.
    final d = await ComplianceService.getAuditExport(days: _days, preview: 10);
    if (!mounted) return;
    setState(() { _data = d; _loading = false; });
  }

  Map<String, dynamic> get _summary => (_data['summary'] as Map<String, dynamic>?) ?? {};
  List get _treatments => (_data['treatments'] as List?) ?? [];
  List get _movements => (_data['movements'] as List?) ?? [];
  List get _milkWeekly => (_data['milk_weekly'] as List?) ?? [];
  List get _finance => (_data['finance_summary'] as List?) ?? [];
  // exact totals of the period (the lists above hold only the preview rows)
  int get _treatmentsTotal => (_summary['treatments_count'] as num?)?.toInt() ?? _treatments.length;
  int get _movementsTotal => (_summary['movements_count'] as num?)?.toInt() ?? _movements.length;

  double _n(dynamic v) { if (v == null) return 0; if (v is num) return v.toDouble(); return double.tryParse(v.toString()) ?? 0; }

  @override
  Widget build(BuildContext context) {
    final generatedAt = _data['generated_at'] != null
        ? DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(_data['generated_at'].toString()).toLocal())
        : '';

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor, elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('compliance_audit'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: [
          DropdownButton<int>(
            value: _days,
            underline: const SizedBox(),
            style: TextStyle(fontSize: 13, color: context.textPrimary, fontWeight: FontWeight.w600),
            items: [30, 60, 90, 180, 365].map((d) => DropdownMenuItem(value: d, child: Text('${d}d'))).toList(),
            onChanged: (v) { setState(() => _days = v!); _load(); },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF16A34A)))
          : RefreshIndicator(
              color: const Color(0xFF16A34A),
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF16A34A), Color(0xFF15803D)],
                        begin: Alignment.topLeft, end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(children: [
                      const Icon(Icons.file_download_outlined, color: Colors.white, size: 28),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('compliance_audit'.tr(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                        if (generatedAt.isNotEmpty)
                          Text('Generated: $generatedAt',
                              style: const TextStyle(fontSize: 11, color: Color(0xFFBBF7D0))),
                      ])),
                      Row(children: [
                        ElevatedButton.icon(
                          onPressed: _share,
                          icon: const Icon(Icons.share, size: 16),
                          label: const Text('Share', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF16A34A),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: _exportCsv,
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('CSV', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF2563EB),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                  const SizedBox(height: 16),

                  // Summary cards
                  Row(children: [
                    _summaryCard('Cows', _summary['total_cows']?.toString() ?? '0', const Color(0xFF2563EB), context.infoBgColor, Icons.pets),
                    const SizedBox(width: 8),
                    _summaryCard('Treatments', _summary['treatments_count']?.toString() ?? '0', const Color(0xFFDC2626), context.errorBgColor, Icons.medication_outlined),
                    const SizedBox(width: 8),
                    _summaryCard('Vaccinations', _summary['vaccinations_count']?.toString() ?? '0', const Color(0xFF7C3AED), context.purpleBgColor, Icons.vaccines),
                    const SizedBox(width: 8),
                    _summaryCard('Movements', _summary['movements_count']?.toString() ?? '0', const Color(0xFFD97706), context.warningBgColor, Icons.swap_horiz),
                  ]),
                  const SizedBox(height: 16),

                  // Milk summary
                  if (_milkWeekly.isNotEmpty) ...[
                    _sectionHeader('Milk Production (Weekly)', Icons.water_drop),
                    ..._milkWeekly.map((w) => _rowTile(
                      'Week of ${_fmtDate(w['week_start'])}',
                      '${_n(w['total_litres']).toStringAsFixed(1)} L',
                    )),
                    const SizedBox(height: 16),
                  ],

                  // Finance summary
                  if (_finance.isNotEmpty) ...[
                    _sectionHeader('Finance Summary', Icons.account_balance_wallet_outlined),
                    ..._finance.map((f) => _rowTile(
                      '${f['type'] == 'income' ? '↑' : '↓'} ${_capitalize(f['category']?.toString() ?? '')}',
                      '₹${_n(f['total']).toStringAsFixed(0)}',
                      color: f['type'] == 'income' ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    )),
                    const SizedBox(height: 16),
                  ],

                  // Treatments
                  if (_treatments.isNotEmpty) ...[
                    _sectionHeader('Treatments ($_treatmentsTotal)', Icons.medication_outlined),
                    ..._treatments.take(10).map((t) => _rowTile(
                      'Cow #${t['cow_tag']} — ${t['medication_name'] ?? 'Unknown'}',
                      _fmtDate(t['treatment_date']),
                    )),
                    if (_treatmentsTotal > 10)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text('+${_treatmentsTotal - 10} more',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                      ),
                    const SizedBox(height: 16),
                  ],

                  // Movements
                  if (_movements.isNotEmpty) ...[
                    _sectionHeader('Movements ($_movementsTotal)', Icons.swap_horiz),
                    ..._movements.take(10).map((m) => _rowTile(
                      'Tag #${m['animal_tag']} — ${_capitalize(m['movement_type']?.toString() ?? '')}',
                      _fmtDate(m['movement_date']),
                    )),
                    if (_movementsTotal > 10)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text('+${_movementsTotal - 10} more',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                      ),
                    const SizedBox(height: 16),
                  ],

                  const SizedBox(height: 80),
                ],
              ),
            ),
    );
  }

  Widget _summaryCard(String label, String value, Color color, Color bg, IconData icon) {
    return Expanded(child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 9, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600),
            textAlign: TextAlign.center),
      ]),
    ));
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(icon, size: 16, color: context.textSecondary),
        const SizedBox(width: 6),
        Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
      ]),
    );
  }

  Widget _rowTile(String label, String value, {Color? color}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(children: [
        Expanded(child: Text(label,
            style: TextStyle(fontSize: 12, color: context.textPrimary))),
        Text(value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: color ?? context.textPrimary)),
      ]),
    );
  }

  // Complete data as CSV / Excel through the background export system, for the
  // same period (the screen itself only loads a preview of each section).
  void _exportCsv() {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day);
    showExportSheet(context,
      reportTypes: const ['treatments', 'vaccinations', 'movement_register', 'milk_entries', 'finance'],
      start: end.subtract(Duration(days: _days)),
      end: end,
    );
  }

  void _share() {
    final buf = StringBuffer();
    buf.writeln('=== FARM AUDIT REPORT ===');
    buf.writeln('Period: Last $_days days');
    buf.writeln('Generated: ${DateFormat('dd MMM yyyy HH:mm').format(DateTime.now())}');
    buf.writeln();
    buf.writeln('SUMMARY');
    buf.writeln('• Total Cows: ${_summary['total_cows'] ?? 0}');
    buf.writeln('• Treatments: ${_summary['treatments_count'] ?? 0}');
    buf.writeln('• Vaccinations: ${_summary['vaccinations_count'] ?? 0}');
    buf.writeln('• Movements: ${_summary['movements_count'] ?? 0}');
    if (_milkWeekly.isNotEmpty) {
      buf.writeln();
      buf.writeln('MILK PRODUCTION (Weekly)');
      for (final w in _milkWeekly) {
        buf.writeln('• Week of ${_fmtDate(w['week_start'])}: ${_n(w['total_litres']).toStringAsFixed(1)} L');
      }
    }
    if (_finance.isNotEmpty) {
      buf.writeln();
      buf.writeln('FINANCE SUMMARY');
      for (final f in _finance) {
        buf.writeln('• ${f['type']?.toString().toUpperCase()} – ${f['category']}: ₹${_n(f['total']).toStringAsFixed(0)}');
      }
    }
    Share.share(buf.toString(), subject: 'Farm Audit Report — $_days days');
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }

  String _capitalize(String s) => s.isNotEmpty ? s[0].toUpperCase() + s.substring(1) : s;
}
