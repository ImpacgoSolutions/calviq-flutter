// lib/widgets/report_truncation_note.dart
//
// Shown above a report's record list when the server returned only the first
// rows of a large period (`detail_truncated: true`). Totals and charts on the
// screen still cover the whole period; the complete rows are one tap away in
// the background export (CSV / Excel).
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ReportTruncationNote extends StatelessWidget {
  const ReportTruncationNote({super.key, required this.shown, required this.total, required this.onExport});

  final int shown;
  final dynamic total; // detail_total from the server (may be absent on older servers)
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final f = NumberFormat.decimalPattern();
    final t = total is num ? f.format(total) : null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(children: [
        const Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFFB45309)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            t == null ? 'Showing the first ${f.format(shown)} records.' : 'Showing the first ${f.format(shown)} of $t records.',
            style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
          ),
        ),
        TextButton(
          onPressed: onExport,
          child: const Text('Export all', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}
