// lib/screens/health/treatment_history_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/treatment_api_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class TreatmentHistoryScreen extends StatefulWidget {
  const TreatmentHistoryScreen({super.key});

  @override
  State<TreatmentHistoryScreen> createState() => _TreatmentHistoryScreenState();
}

class _TreatmentHistoryScreenState extends State<TreatmentHistoryScreen> {
  // Server-side pagination: records are loaded 50 at a time as the user
  // scrolls; search and the tabs are applied by the server.
  final _list = PaginatedListController(endpoint: '/treatments');
  Map<String, int> _counts = const {'total': 0, 'followup': 0, 'withdrawal': 0};
  Timer? _searchDebounce;
  String _filter = 'All'; // All | Follow-up | Completed
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _loadTreatments();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _list.removeListener(_onListChanged);
    _list.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 (keeping the current search/tab) and the summary counts.
  /// Used on open, pull-to-refresh and after add / delete / follow-up done.
  Future<void> _loadTreatments() => Future.wait([_list.refresh(), _loadCounts()]);

  Future<void> _loadCounts() async {
    final c = await TreatmentApiService.getTreatmentCounts();
    if (mounted) setState(() => _counts = c);
  }

  Map<String, String?> _serverFilters() => {
        'search': _searchQuery,
        'requires_followup': _filter == 'Follow-up'
            ? 'true'
            : _filter == 'Completed'
                ? 'false'
                : null,
      };

  void _applyFilters() => _list.setFilters(_serverFilters());

  void _onSearchChanged(String v) {
    setState(() => _searchQuery = v);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _applyFilters);
  }

  // ─── Derived ────────────────────────────────────────────────────────────────

  bool _requiresFollowup(Map<String, dynamic> t) {
    final v = t['requires_followup'];
    if (v == null) return false;
    if (v is bool) return v;
    if (v is String) return v.toLowerCase() == 'true';
    if (v is int) return v != 0;
    return false;
  }

  bool _isWithdrawalActive(Map<String, dynamic> t) {
    final ends = t['withdrawal_ends_at'];
    if (ends == null) return false;
    try {
      return DateTime.parse(ends.toString()).isAfter(DateTime.now());
    } catch (_) { return false; }
  }

  // Search + tab filtering now happens on the server (applied before paging).
  List<Map<String, dynamic>> get _filtered => _list.items;

  int get _followupCount => _counts['followup'] ?? 0;
  int get _withdrawalCount => _counts['withdrawal'] ?? 0;

  // ─── Helpers ────────────────────────────────────────────────────────────────

  double _toDouble(dynamic v) => v == null ? 0 : double.tryParse(v.toString()) ?? 0;

  String _fmtDate(dynamic v) {
    if (v == null) return '-';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(v.toString()));
    } catch (_) { return v.toString(); }
  }

  String _relDate(dynamic v) {
    if (v == null) return '-';
    try {
      final d = DateTime.parse(v.toString());
      final diff = DateTime.now().difference(d).inDays;
      if (diff == 0) return 'Today';
      if (diff == 1) return 'Yesterday';
      if (diff < 7) return '$diff days ago';
      return DateFormat('dd MMM yyyy').format(d);
    } catch (_) { return v.toString(); }
  }

  // ─── Actions ────────────────────────────────────────────────────────────────

  Future<void> _deleteTreatment(String id, String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('common_delete'.tr(),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        content: Text('cow_profile_delete_confirm'.tr(args: [label]),
            style: TextStyle(fontSize: 14, color: context.textSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('common_cancel'.tr(), style: TextStyle(color: context.textSecondary))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: Text('common_delete'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await TreatmentApiService.deleteTreatment(id);
    if (mounted) {
      if (ok) {
        _loadTreatments();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('common_delete'.tr()), backgroundColor: const Color(0xFF10B981)));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('common_failed'.tr()), backgroundColor: const Color(0xFFEF4444)));
      }
    }
  }

  Future<void> _markFollowUpDone(String id) async {
    final ok = await TreatmentApiService.markFollowUpComplete(id);
    if (mounted) {
      if (ok) {
        _loadTreatments();
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('common_done'.tr()), backgroundColor: const Color(0xFF10B981)));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('common_failed'.tr()), backgroundColor: const Color(0xFFEF4444)));
      }
    }
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('dashboard_treatment'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF2563EB), size: 24),
            tooltip: 'health_add_treatment'.tr(),
            onPressed: () async {
              await context.push('/health/add-treatment');
              _loadTreatments();
            },
          ),
        ],
      ),
      body: !_list.hasStarted || (_list.isLoading && filtered.isEmpty && _searchQuery.isEmpty && _filter == 'All')
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
          : Column(
              children: [
                _buildStatsRow(),
                _buildSearchBar(),
                _buildFilterTabs(),
                Expanded(
                  child: _list.isLoading && filtered.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
                      : filtered.isEmpty
                          ? (_list.hasError ? _buildError() : _buildEmpty())
                          : RefreshIndicator(
                              onRefresh: _loadTreatments,
                              color: const Color(0xFF2563EB),
                              child: NotificationListener<ScrollNotification>(
                                onNotification: _list.onScroll,
                                child: ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  itemCount: filtered.length + (_list.hasNext || _list.hasError ? 1 : 0),
                                  itemBuilder: (_, i) => i < filtered.length
                                      ? _buildCard(filtered[i])
                                      : _buildListFooter(),
                                ),
                              ),
                            ),
                ),
              ],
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
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF2563EB)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFF2563EB))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2563EB))),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  // ─── Stats Row ──────────────────────────────────────────────────────────────

  Widget _buildStatsRow() {
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          _stat('herd_total'.tr(), '${_counts['total'] ?? 0}', const Color(0xFF2563EB)),
          const SizedBox(width: 10),
          _stat('health_requires_followup'.tr(), '$_followupCount', const Color(0xFFF59E0B)),
          const SizedBox(width: 10),
          _stat('dashboard_withdrawals'.tr(), '$_withdrawalCount', const Color(0xFFDC2626)),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]),
    ),
  );

  // ─── Search ─────────────────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        decoration: BoxDecoration(
          color: context.neutralBgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.borderColor),
        ),
        child: Row(
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 12),
              child: Icon(Icons.search, size: 18, color: Color(0xFF94A3B8)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'health_search_hint'.tr(),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                ),
                style: TextStyle(fontSize: 13, color: context.textPrimary),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Color(0xFF94A3B8)),
                onPressed: () {
                  _searchCtrl.clear();
                  _searchDebounce?.cancel();
                  setState(() => _searchQuery = '');
                  _applyFilters();
                },
              ),
          ],
        ),
      ),
    );
  }

  // ─── Filter Tabs ────────────────────────────────────────────────────────────

  Widget _buildFilterTabs() {
    const tabs = ['All', 'Follow-up', 'Completed'];
    final tabLabels = ['cow_list_filter_all'.tr(), 'health_requires_followup'.tr(), 'common_done'.tr()];
    const colors = [Color(0xFF2563EB), Color(0xFFF59E0B), Color(0xFF10B981)];
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final active = _filter == tabs[i];
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _filter = tabs[i]);
                _applyFilters(); // resets to page 1 on the server
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? colors[i] : context.neutralBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(tabLabels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600,
                      color: active ? Colors.white : context.textSecondary,
                    )),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ─── Treatment Card ─────────────────────────────────────────────────────────

  Widget _buildCard(Map<String, dynamic> t) {
    final medName = t['medication_name']?.toString() ?? 'Unknown Medication';
    final cowTag = t['cow_tag']?.toString() ?? '-';
    final treatType = t['treatment_type']?.toString() ?? '-';
    final date = t['treatment_date'];
    final vetName = t['vet_name']?.toString() ?? '';
    final diagnosis = t['diagnosis']?.toString() ?? '';
    final cost = _toDouble(t['cost']);
    final followup = _requiresFollowup(t);
    final nextDate = t['next_treatment_date'];
    final withdrawal = _isWithdrawalActive(t);
    final withdrawalEnds = t['withdrawal_ends_at'];
    final batchNo = t['batch_number']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: context.infoBgColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.medication, color: Color(0xFF2563EB), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(medName,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 3),
                          Text('$treatType · Cow $cowTag',
                              style: TextStyle(fontSize: 12, color: context.textSecondary)),
                        ],
                      ),
                    ),
                    if (cost > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: context.successBgColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFD1FAE5)),
                        ),
                        child: Text('₹${cost.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                      ),
                  ],
                ),
                if (diagnosis.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('${'health_diagnosis'.tr()}: $diagnosis',
                      style: TextStyle(fontSize: 12, color: context.textPrimary),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 10),
                // Info chips
                Wrap(
                  spacing: 6, runSpacing: 6,
                  children: [
                    _chip(Icons.calendar_today, _relDate(date), context.textSecondary),
                    if (vetName.isNotEmpty)
                      _chip(Icons.person, vetName, const Color(0xFF7C3AED)),
                    if (batchNo.isNotEmpty)
                      _chip(Icons.qr_code_2, '${'health_batch_number'.tr()}: $batchNo', context.textSecondary),
                    if (withdrawal)
                      _chip(Icons.timer_off, 'health_withdrawal_note'.tr(args: [_fmtDate(withdrawalEnds)]), const Color(0xFFDC2626)),
                    if (followup && nextDate != null)
                      _chip(Icons.event_repeat, '${'health_followup'.tr()}: ${_fmtDate(nextDate)}', const Color(0xFFF59E0B)),
                  ],
                ),
              ],
            ),
          ),
          // Action bar
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: context.borderColor))),
            child: Row(
              children: [
                if (followup) ...[
                  _actionBtn(
                    Icons.check_circle_outline, 'health_requires_followup'.tr(),
                    () => _markFollowUpDone(t['id'].toString()),
                    color: const Color(0xFF10B981),
                  ),
                  _vDivider(),
                ],
                _actionBtn(
                  Icons.delete_outline, 'common_delete'.tr(),
                  () => _deleteTreatment(t['id'].toString(), medName),
                  color: const Color(0xFFDC2626),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
      ],
    ),
  );

  Widget _actionBtn(IconData icon, String label, VoidCallback onTap,
      {Color color = const Color(0xFF6B7280)}) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 5),
                Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
      );

  Widget _vDivider() => SizedBox(
      width: 1, height: 40, child: VerticalDivider(thickness: 1, color: context.borderColor));

  // ─── Empty ──────────────────────────────────────────────────────────────────

  Widget _buildEmpty() {
    return const EmptyStateWidget(
      icon: Icons.medical_services_outlined,
      title: 'No Treatment Records',
      subtitle: 'Treatment history and medication records for your animals will appear here.',
    );
  }
}
