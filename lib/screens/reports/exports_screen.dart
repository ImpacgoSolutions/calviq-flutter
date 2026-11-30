// lib/screens/reports/exports_screen.dart
//
// History of Excel / CSV exports (REPORT_EXPORT_AUDIT.md §3.7). Jobs run on
// the server, so the user can leave this screen at any time; while a visible
// job is queued / processing it is re-fetched every 3 s and updated in place.
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:calviq/services/export_service.dart';
import 'package:calviq/utils/app_theme.dart';

class ExportsScreen extends StatefulWidget {
  const ExportsScreen({super.key, this.controller});

  /// Injectable for tests; defaults to a controller on GET /api/exports.
  final ExportsController? controller;

  @override
  State<ExportsScreen> createState() => _ExportsScreenState();
}

class _ExportsScreenState extends State<ExportsScreen> {
  late final ExportsController _c = widget.controller ?? ExportsController();

  static const _green = Color(0xFF16A34A);
  static final _dateFmt = DateFormat('d MMM yyyy');
  static final _dateTimeFmt = DateFormat('d MMM yyyy, HH:mm');

  @override
  void initState() {
    super.initState();
    _c.refresh();
  }

  @override
  void dispose() {
    _c.dispose(); // also stops polling
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : _green,
    ));
  }

  Future<void> _download(Map<String, dynamic> job) async {
    try {
      await _c.runBusy(job['job_id'].toString(), () => ExportService.downloadAndShare(job));
    } catch (e) {
      _snack(ExportService.friendlyError(e), error: true);
      _c.pollOnce();
    }
  }

  Future<void> _cancel(Map<String, dynamic> job) async {
    try {
      final r = await _c.cancel(job);
      if (r != null) _snack('Export cancelled');
    } catch (e) {
      _snack(ExportService.friendlyError(e), error: true);
    }
  }

  Future<void> _retry(Map<String, dynamic> job) async {
    try {
      final r = await _c.retry(job);
      if (r != null) _snack('Export started — you can keep using the app');
    } catch (e) {
      _snack(ExportService.friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('Exports'),
        backgroundColor: context.surfaceColor,
        elevation: 0,
        surfaceTintColor: context.surfaceColor,
      ),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final items = _c.items;
          final list = _c.list;
          if (list.isLoading && items.isEmpty) {
            return const Center(child: CircularProgressIndicator(color: _green));
          }
          return RefreshIndicator(
            color: _green,
            onRefresh: _c.refresh,
            child: NotificationListener<ScrollNotification>(
              onNotification: list.onScroll,
              child: items.isEmpty
                  ? _empty(list.hasError)
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: items.length + 1,
                      itemBuilder: (context, i) {
                        if (i == items.length) return _footer();
                        return _JobCard(
                          job: items[i],
                          busy: _c.isBusy(items[i]['job_id']?.toString() ?? ''),
                          dateFmt: _dateFmt,
                          dateTimeFmt: _dateTimeFmt,
                          onDownload: () => _download(items[i]),
                          onCancel: () => _cancel(items[i]),
                          onRetry: () => _retry(items[i]),
                        );
                      },
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _footer() {
    final list = _c.list;
    if (list.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: _green)),
      );
    }
    if (list.hasError) {
      return Center(
        child: TextButton(onPressed: list.retry, child: const Text('Could not load more — retry')),
      );
    }
    return const SizedBox(height: 24);
  }

  Widget _empty(bool error) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        children: [
          const SizedBox(height: 80),
          Icon(error ? Icons.cloud_off_rounded : Icons.download_for_offline_outlined,
              size: 56, color: context.textSecondary),
          const SizedBox(height: 12),
          Text(error ? 'Could not load exports' : 'No exports yet',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary)),
          const SizedBox(height: 6),
          Text(
            error
                ? 'Pull down to try again.'
                : 'Use the download button on a report to export it to Excel or CSV.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: context.textSecondary),
          ),
        ],
      );
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.busy,
    required this.dateFmt,
    required this.dateTimeFmt,
    required this.onDownload,
    required this.onCancel,
    required this.onRetry,
  });

  final Map<String, dynamic> job;
  final bool busy;
  final DateFormat dateFmt;
  final DateFormat dateTimeFmt;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  String _fmt(DateFormat f, dynamic v) {
    if (v == null) return '';
    final d = DateTime.tryParse(v.toString());
    return d == null ? v.toString() : f.format(d.toLocal());
  }

  String _period() {
    final p = job['params'] is Map ? job['params'] as Map : const {};
    final s = p['start_date'], e = p['end_date'];
    if (s == null && e == null) return 'All dates';
    if (s != null && e != null) return '${_fmt(dateFmt, s)} – ${_fmt(dateFmt, e)}';
    return s != null ? 'From ${_fmt(dateFmt, s)}' : 'Until ${_fmt(dateFmt, e)}';
  }

  static String _size(dynamic v) {
    final b = (v as num?)?.toDouble();
    if (b == null) return '';
    if (b < 1024) return '${b.toInt()} B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final status = job['status']?.toString() ?? '';
    final progress = ((job['progress'] as num?)?.toInt() ?? 0).clamp(0, 100);
    final format = (job['format']?.toString() ?? 'xlsx') == 'csv' ? 'CSV' : 'Excel';
    final title = job['report_title']?.toString() ??
        ExportService.titleFor(job['report_type']?.toString() ?? '');

    late final String label;
    late final Color color;
    switch (status) {
      case ExportStatus.queued:
        label = 'Queued';
        color = const Color(0xFF64748B);
        break;
      case ExportStatus.processing:
        label = 'Processing $progress%';
        color = const Color(0xFF2563EB);
        break;
      case ExportStatus.completed:
        label = 'Ready';
        color = const Color(0xFF16A34A);
        break;
      case ExportStatus.failed:
        label = 'Failed';
        color = const Color(0xFFDC2626);
        break;
      case ExportStatus.cancelled:
        label = 'Cancelled';
        color = const Color(0xFF94A3B8);
        break;
      case ExportStatus.expired:
        label = 'Expired';
        color = const Color(0xFFD97706);
        break;
      default:
        label = status;
        color = const Color(0xFF64748B);
    }

    final rows = (job['row_count'] as num?)?.toInt();
    final details = <String>[
      _period(),
      if (status == ExportStatus.completed && rows != null) '${NumberFormat.decimalPattern().format(rows)} rows',
      if (status == ExportStatus.completed && job['file_size'] != null) _size(job['file_size']),
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
          ),
          _chip(format, const Color(0xFF0D9488)),
          const SizedBox(width: 6),
          _chip(label, color),
        ]),
        const SizedBox(height: 6),
        Text(details.where((s) => s.isNotEmpty).join('  ·  '),
            style: TextStyle(fontSize: 12, color: context.textSecondary)),
        Text('Requested ${_fmt(dateTimeFmt, job['created_at'])}',
            style: TextStyle(fontSize: 11, color: context.textSecondary)),
        if (status == ExportStatus.processing || status == ExportStatus.queued) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: status == ExportStatus.queued ? null : progress / 100,
              minHeight: 6,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
        if (status == ExportStatus.failed && (job['error']?.toString().isNotEmpty ?? false)) ...[
          const SizedBox(height: 8),
          Text(job['error'].toString(),
              style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
        ],
        if (status == ExportStatus.completed && job['expires_at'] != null) ...[
          const SizedBox(height: 2),
          Text('Available until ${_fmt(dateTimeFmt, job['expires_at'])}',
              style: TextStyle(fontSize: 11, color: context.textSecondary)),
        ],
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (busy)
            const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (status == ExportStatus.completed)
            TextButton.icon(
              onPressed: onDownload,
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: const Text('Download & share'),
            )
          else if (ExportStatus.isActive(job))
            TextButton.icon(
              onPressed: onCancel,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Cancel'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFDC2626)),
            )
          else if (ExportStatus.isRetryable(job))
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
        ]),
      ]),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      );
}
