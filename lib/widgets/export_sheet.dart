// lib/widgets/export_sheet.dart
//
// Bottom sheet that starts an asynchronous Excel / CSV export
// (REPORT_EXPORT_AUDIT.md §3.7). The server builds the file in the background;
// the user can keep using the app and finds the file under Reports → Exports.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:calviq/services/export_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/screens/reports/exports_screen.dart';

const _green = Color(0xFF166634);

/// Date range a report screen is showing for its period chip
/// ('day' | 'week' | 'month' | 'year' | 'custom'), matching the server's
/// report periods (week = last 7 days, month / year = to date).
DateTimeRange exportRangeForFilter(String filter, DateTime? customStart, DateTime? customEnd) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (filter) {
    case 'custom':
      if (customStart != null && customEnd != null) {
        return DateTimeRange(start: customStart, end: customEnd);
      }
      return DateTimeRange(start: DateTime(today.year, today.month, 1), end: today);
    case 'day':
      return DateTimeRange(start: today, end: today);
    case 'week':
      return DateTimeRange(start: today.subtract(const Duration(days: 7)), end: today);
    case 'year':
      return DateTimeRange(start: DateTime(today.year, 1, 1), end: today);
    case 'month':
    default:
      return DateTimeRange(start: DateTime(today.year, today.month, 1), end: today);
  }
}

/// Opens the export sheet. [reportTypes] first = default selection.
Future<void> showExportSheet(
  BuildContext context, {
  required List<String> reportTypes,
  Map<String, String>? titles,
  DateTime? start,
  DateTime? end,
  Map<String, String>? filters,
}) async {
  assert(reportTypes.isNotEmpty);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final navigator = Navigator.of(context);
  final job = await showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardColor,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _ExportSheet(
      reportTypes: reportTypes,
      titles: titles ?? const {},
      start: start,
      end: end,
      filters: filters,
    ),
  );
  if (job == null || messenger == null) return;
  final duplicate = (job['message']?.toString() ?? '').toLowerCase().contains('already');
  messenger.showSnackBar(SnackBar(
    content: Text(duplicate
        ? 'This export is already in progress'
        : 'Export started — you can keep using the app'),
    duration: const Duration(seconds: 5),
    action: SnackBarAction(
      label: 'View',
      onPressed: () => navigator.push(
          MaterialPageRoute(builder: (_) => const ExportsScreen())),
    ),
  ));
}

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({
    required this.reportTypes,
    required this.titles,
    this.start,
    this.end,
    this.filters,
  });
  final List<String> reportTypes;
  final Map<String, String> titles;
  final DateTime? start;
  final DateTime? end;
  final Map<String, String>? filters;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  final _guard = ExportRequestGuard();
  late String _type = widget.reportTypes.first;
  String _format = 'xlsx';
  DateTimeRange? _range;
  String? _error;

  static final _fmt = DateFormat('d MMM yyyy');

  @override
  void initState() {
    super.initState();
    if (widget.start != null && widget.end != null) {
      _range = DateTimeRange(start: widget.start!, end: widget.end!);
    }
  }

  String _title(String t) => widget.titles[t] ?? ExportService.titleFor(t);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (r != null && mounted) setState(() => _range = r);
  }

  Future<void> _submit() async {
    if (_guard.busy) return;
    try {
      final pending = _guard.run(() => ExportService.create(
            reportType: _type,
            format: _format,
            start: _range?.start,
            end: _range?.end,
            filters: widget.filters,
          ));
      setState(() => _error = null); // guard is busy now → button disabled
      final job = await pending;
      if (job != null && mounted) Navigator.pop(context, job);
    } catch (e) {
      if (mounted) setState(() => _error = ExportService.friendlyError(e));
    } finally {
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _guard.busy;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: _green.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.file_download_outlined, color: _green, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Export data', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  Text('The file is prepared in the background',
                      style: TextStyle(fontSize: 12, color: context.textSecondary)),
                ]),
              ),
            ]),
            if (widget.reportTypes.length > 1) ...[
              const SizedBox(height: 18),
              _label('Report'),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: widget.reportTypes.map((t) => ChoiceChip(
                  label: Text(_title(t)),
                  selected: _type == t,
                  selectedColor: _green.withValues(alpha: 0.15),
                  onSelected: busy ? null : (_) => setState(() => _type = t),
                )).toList(),
              ),
            ],
            const SizedBox(height: 18),
            _label('Format'),
            Row(children: [
              _formatChip('xlsx', 'Excel', Icons.grid_on_rounded),
              const SizedBox(width: 8),
              _formatChip('csv', 'CSV', Icons.description_outlined),
            ]),
            const SizedBox(height: 18),
            _label('Period'),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: busy ? null : _pickRange,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: context.borderColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Icon(Icons.date_range, size: 18, color: context.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _range == null ? 'All dates' : '${_fmt.format(_range!.start)} – ${_fmt.format(_range!.end)}',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimary),
                    ),
                  ),
                  Text('Change', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _green.withValues(alpha: 0.9))),
                ]),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.errorBgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.errorBorderColor),
                ),
                child: Text(_error!, style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: busy ? null : _submit,
                icon: busy
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.file_download_outlined),
                label: Text(busy ? 'Starting…' : 'Export'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.textSecondary)),
      );

  Widget _formatChip(String value, String label, IconData icon) {
    final sel = _format == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _guard.busy ? null : () => setState(() => _format = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: sel ? _green.withValues(alpha: 0.1) : context.neutralBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: sel ? _green : context.borderColor),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: sel ? _green : context.textSecondary),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: sel ? _green : context.textPrimary)),
          ]),
        ),
      ),
    );
  }
}
