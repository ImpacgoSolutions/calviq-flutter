// lib/screens/health/health_issues_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/health_management_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:calviq/screens/more/health_issue_detail_screen.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class HealthIssuesScreen extends StatefulWidget {
  const HealthIssuesScreen({super.key});

  @override
  State<HealthIssuesScreen> createState() => _HealthIssuesScreenState();
}

class _HealthIssuesScreenState extends State<HealthIssuesScreen> {
  // Server-side pagination: issues are loaded 50 at a time as the user
  // scrolls; the status tabs and priority chips are applied by the server.
  // The stat tiles come from the server's farm-wide `summary`.
  final _list = PaginatedListController(endpoint: '/healthissue');
  Map<String, dynamic>? _summary;
  String _statusFilter = 'All';
  String _priorityFilter = 'All';

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _loadIssues();
  }

  @override
  void dispose() {
    _list.removeListener(_onListChanged);
    _list.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (!mounted) return;
    setState(() {
      // Keep the last tile values while a reload is in flight.
      if (!_list.isLoading) _summary = _list.summary;
    });
  }

  /// Reloads page 1 (keeping the current tab / priority) and the summary.
  /// Used on open, pull-to-refresh and after report / resolve / detail.
  Future<void> _loadIssues() => _list.refresh();

  Map<String, String?> _serverFilters() => {
        'status': _statusFilter == 'Active'
            ? 'active'
            : _statusFilter == 'Resolved'
                ? 'resolved'
                : null,
        'priority': _priorityFilter == 'All' ? null : _priorityFilter.toLowerCase(),
      };

  void _applyFilters() => _list.setFilters(_serverFilters());

  // ─── Derived ────────────────────────────────────────────────────────────────

  bool _isActive(Map<String, dynamic> issue) {
    final a = issue['is_active'];
    if (a == null) return true;
    if (a is bool) return a;
    if (a is String) return a.toLowerCase() == 'true';
    return true;
  }

  // Status + priority filtering now happens on the server (before paging).
  List<Map<String, dynamic>> get _filtered => _list.items;

  int _summaryInt(String key) => (_summary?[key] as num?)?.toInt() ?? 0;
  int get _totalCount => _summaryInt('total_count');
  int get _activeCount => _summaryInt('active_count');
  int get _criticalCount => _summaryInt('critical_count');

  // ─── Helpers ────────────────────────────────────────────────────────────────

  Color _priorityColor(String? p) {
    switch ((p ?? '').toLowerCase()) {
      case 'critical': return const Color(0xFF7C3AED);
      case 'high':     return const Color(0xFFEF4444);
      case 'medium':   return const Color(0xFFF59E0B);
      case 'low':      return const Color(0xFF10B981);
      default:         return context.textSecondary;
    }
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

  Future<void> _resolveIssue(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Resolve Issue?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        content: Text('Mark this health issue as resolved?',
            style: TextStyle(fontSize: 14, color: context.textSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('common_cancel'.tr(), style: TextStyle(color: context.textSecondary))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: Text('common_confirm'.tr(), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await HealthManagementService.resolveIssue(id);
      _loadIssues();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('common_success'.tr()),
            backgroundColor: const Color(0xFF10B981)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('common_failed'.tr()),
            backgroundColor: const Color(0xFFEF4444)));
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
        title: Text('health_title'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF15803D), size: 24),
            tooltip: 'health_add_treatment'.tr(),
            onPressed: () async {
              await context.push('/health/report-issue');
              _loadIssues();
            },
          ),
        ],
      ),
      body: !_list.hasStarted ||
              (_list.isLoading && filtered.isEmpty && _statusFilter == 'All' && _priorityFilter == 'All')
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)))
          : Column(
              children: [
                _buildStatsRow(),
                _buildFilterTabs(),
                _buildPriorityFilter(),
                Expanded(
                  child: _list.isLoading && filtered.isEmpty
                      ? const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)))
                      : filtered.isEmpty
                          ? (_list.hasError ? _buildError() : _buildEmpty())
                          : RefreshIndicator(
                              onRefresh: _loadIssues,
                              color: const Color(0xFF15803D),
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
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF15803D)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFF15803D))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF15803D))),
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
          _stat('herd_total'.tr(), '$_totalCount', const Color(0xFF2563EB)),
          const SizedBox(width: 10),
          _stat('dashboard_active'.tr(), '$_activeCount', const Color(0xFFDC2626)),
          const SizedBox(width: 10),
          _stat('dashboard_urgent'.tr(), '$_criticalCount', const Color(0xFF7C3AED)),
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

  // ─── Filter Tabs ────────────────────────────────────────────────────────────

  Widget _buildFilterTabs() {
    const tabs = ['All', 'Active', 'Resolved'];
    return Container(
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: tabs.map((t) {
          final active = _statusFilter == t;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _statusFilter = t);
                _applyFilters(); // resets to page 1 on the server
              },
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF15803D) : context.neutralBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(t,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600,
                      color: active ? Colors.white : context.textSecondary,
                    )),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── Priority Filter ────────────────────────────────────────────────────────

  Widget _buildPriorityFilter() {
    const priorities = ['All', 'Critical', 'High', 'Medium', 'Low'];
    return Container(
      height: 44,
      color: context.bgColor,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: priorities.map((p) {
          final active = _priorityFilter == p;
          final color = p == 'All' ? context.textSecondary : _priorityColor(p);
          return GestureDetector(
            onTap: () {
              setState(() => _priorityFilter = p);
              _applyFilters(); // resets to page 1 on the server
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: active ? color : context.cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? color : context.borderColor),
              ),
              child: Text(p,
                  style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600,
                    color: active ? Colors.white : color,
                  )),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── Issue Card ─────────────────────────────────────────────────────────────

  Widget _buildCard(Map<String, dynamic> issue) {
    final priority = issue['priority']?.toString() ?? 'Medium';
    final pColor = _priorityColor(priority);
    final active = _isActive(issue);
    final issueType = issue['issue_type']?.toString() ?? 'General';
    final issueName = issue['issue_name']?.toString().isNotEmpty == true
        ? issue['issue_name'].toString()
        : issue['description']?.toString() ?? 'Unknown Issue';
    final cowTag = issue['cow_tag']?.toString() ?? issue['calf_tag']?.toString() ?? '-';
    final notes = issue['notes']?.toString() ?? '';
    final treatment = issue['treatment_given']?.toString() ?? '';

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
                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                          color: pColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.warning_rounded, color: pColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(issueName,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary),
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 3),
                          Text('$issueType · Cow $cowTag',
                              style: TextStyle(fontSize: 12, color: context.textSecondary)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: pColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: pColor.withValues(alpha: 0.3)),
                          ),
                          child: Text(priority,
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: pColor)),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: active ? context.errorBgColor : context.successBgColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(active ? 'dashboard_active'.tr() : 'common_done'.tr(),
                              style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w600,
                                color: active ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
                              )),
                        ),
                      ],
                    ),
                  ],
                ),
                if (notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(notes,
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.access_time, size: 13, color: Color(0xFF9CA3AF)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(_relDate(issue['created_at']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF))),
                    ),
                    if (treatment.isNotEmpty) ...[
                      const SizedBox(width: 12),
                      const Icon(Icons.medical_services, size: 13, color: Color(0xFF3B82F6)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('Tx: $treatment',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF3B82F6)),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          // Action bar
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: context.dividerColor))),
            child: Row(
              children: [
                _actionBtn(
                  Icons.visibility_outlined, 'common_view_all'.tr(),
                  () => Navigator.of(context, rootNavigator: true)
                      .push(MaterialPageRoute(
                        builder: (_) => HealthIssueDetailScreen(issueId: issue['id'].toString()),
                      ))
                      .then((_) => _loadIssues()),
                ),
                if (active) ...[
                  _vDivider(),
                  _actionBtn(
                    Icons.check_circle_outline, 'common_done'.tr(),
                    () => _resolveIssue(issue['id'].toString()),
                    color: const Color(0xFF10B981),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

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
      width: 1, height: 40, child: VerticalDivider(thickness: 1, color: context.dividerColor));

  // ─── Empty ──────────────────────────────────────────────────────────────────

  Widget _buildEmpty() {
    return const EmptyStateWidget(
      icon: Icons.health_and_safety_outlined,
      title: 'No Health Issues',
      subtitle: 'Great news — no health issues recorded. Your animals appear to be in good health.',
      iconColor: Color(0xFF16A34A),
    );
  }
}
