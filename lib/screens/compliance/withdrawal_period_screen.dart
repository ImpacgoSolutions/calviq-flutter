import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/paginated_list_controller.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class WithdrawalPeriodScreen extends StatefulWidget {
  const WithdrawalPeriodScreen({super.key});
  @override
  State<WithdrawalPeriodScreen> createState() => _WithdrawalPeriodScreenState();
}

class _WithdrawalPeriodScreenState extends State<WithdrawalPeriodScreen> {
  // Server-side pagination: active withdrawals load 50 at a time (sorted by
  // withdrawal_ends_at ASC on the server); the Urgent / Warning / Safe chips
  // come from the server's `summary` over all matching rows.
  final _list = PaginatedListController(endpoint: '/treatments/withdrawal-active');

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _load();
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() => _list.refresh();

  int _summaryCount(String key) {
    final v = _list.summary?[key];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  int _daysRemaining(dynamic endsAt) {
    if (endsAt == null) return 0;
    try {
      final end = DateTime.parse(endsAt.toString());
      final now = DateTime.now();
      return end.difference(DateTime(now.year, now.month, now.day)).inDays;
    } catch (_) { return 0; }
  }

  @override
  Widget build(BuildContext context) {
    final items = _list.items;
    final urgent = _summaryCount('urgent');
    final warning = _summaryCount('warning');
    final safe = _summaryCount('safe');

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('compliance_withdrawal'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
      ),
      body: !_list.hasStarted || (_list.isLoading && items.isEmpty)
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : RefreshIndicator(
              color: const Color(0xFFDC2626),
              onRefresh: _load,
              child: items.isEmpty
                  ? (_list.hasError ? _buildError() : _emptyState())
                  : Column(children: [
                      // Summary strip
                      Container(
                        color: context.cardColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(children: [
                          _chip('dashboard_urgent'.tr(), urgent, const Color(0xFFDC2626), context.errorBgColor),
                          const SizedBox(width: 8),
                          _chip('Warning', warning, const Color(0xFFD97706), context.warningBgColor),
                          const SizedBox(width: 8),
                          _chip('Safe', safe, const Color(0xFF16A34A), context.successBorderColor),
                        ]),
                      ),
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: items.length + (_list.hasNext || _list.hasError ? 1 : 0),
                            itemBuilder: (_, i) => i < items.length
                                ? _card(items[i])
                                : _buildListFooter(),
                          ),
                        ),
                      ),
                    ]),
            ),
    );
  }

  // ─── Pagination footer / error ──────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFDC2626)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFFDC2626))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFDC2626))),
      ),
    );
  }

  Widget _buildError() => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
              const SizedBox(height: 8),
              Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
              const SizedBox(height: 8),
              TextButton(onPressed: _list.retry, child: const Text('Retry')),
            ]),
          ),
        ],
      );

  Widget _chip(String label, int count, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text('$count', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
      ]),
    ));
  }

  Widget _card(Map<String, dynamic> item) {
    final days = _daysRemaining(item['withdrawal_ends_at']);
    final Color urgencyColor;
    final Color urgencyBg;
    final String urgencyLabel;
    if (days <= 0) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = context.errorBgColor;
      urgencyLabel = 'EXPIRED';
    } else if (days <= 2) {
      urgencyColor = const Color(0xFFDC2626);
      urgencyBg = context.errorBgColor;
      urgencyLabel = '$days day${days == 1 ? '' : 's'} left';
    } else if (days <= 5) {
      urgencyColor = const Color(0xFFD97706);
      urgencyBg = context.warningBgColor;
      urgencyLabel = '$days days left';
    } else {
      urgencyColor = const Color(0xFF16A34A);
      urgencyBg = context.successBorderColor;
      urgencyLabel = '$days days left';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: urgencyColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: urgencyBg, borderRadius: BorderRadius.circular(8)),
              child: Icon(Icons.no_drinks_outlined, color: urgencyColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Cow #${item['cow_tag'] ?? 'Unknown'}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
              if (item['diagnosis'] != null && item['diagnosis'].toString().isNotEmpty)
                Text(item['diagnosis'].toString(),
                    style: TextStyle(fontSize: 12, color: context.textSecondary)),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: urgencyBg, borderRadius: BorderRadius.circular(20)),
              child: Text(urgencyLabel,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: urgencyColor)),
            ),
          ]),
          Divider(height: 18, color: context.borderColor),
          Row(children: [
            Flexible(child: _infoChip(Icons.medication_outlined, item['medication_name']?.toString() ?? 'Unknown med')),
            const SizedBox(width: 10),
            Flexible(child: _infoChip(Icons.calendar_today_outlined, _fmtDate(item['withdrawal_ends_at']))),
          ]),
          if (item['vet_name'] != null && item['vet_name'].toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoChip(Icons.person_outline, 'Vet: ${item['vet_name']}'),
          ],
        ]),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 14, color: context.textSecondary),
      const SizedBox(width: 4),
      Flexible(child: Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: context.textSecondary))),
    ]);
  }

  Widget _emptyState() {
    return const EmptyStateWidget(
      icon: Icons.timer_outlined,
      title: 'No Withdrawal Records',
      subtitle: 'Medicine withdrawal periods for treated animals will be tracked here.',
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
