// lib/screens/health/health_issues_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/health_management_service.dart';
import 'package:dfms/screens/more/health_issue_detail_screen.dart';

class HealthIssuesScreen extends StatefulWidget {
  const HealthIssuesScreen({super.key});

  @override
  State<HealthIssuesScreen> createState() => _HealthIssuesScreenState();
}

class _HealthIssuesScreenState extends State<HealthIssuesScreen> {
  List<Map<String, dynamic>> _issues = [];
  bool _loading = true;
  String _statusFilter = 'All';
  String _priorityFilter = 'All';

  @override
  void initState() {
    super.initState();
    _loadIssues();
  }

  Future<void> _loadIssues() async {
    setState(() => _loading = true);
    final data = await HealthManagementService.fetchIssues();
    if (mounted) setState(() { _issues = data; _loading = false; });
  }

  // ─── Derived ────────────────────────────────────────────────────────────────

  bool _isActive(Map<String, dynamic> issue) {
    final a = issue['is_active'];
    if (a == null) return true;
    if (a is bool) return a;
    if (a is String) return a.toLowerCase() == 'true';
    return true;
  }

  List<Map<String, dynamic>> get _filtered {
    return _issues.where((issue) {
      if (_statusFilter == 'Active' && !_isActive(issue)) return false;
      if (_statusFilter == 'Resolved' && _isActive(issue)) return false;
      if (_priorityFilter != 'All') {
        final p = (issue['priority'] ?? '').toString().toLowerCase();
        if (p != _priorityFilter.toLowerCase()) return false;
      }
      return true;
    }).toList();
  }

  int get _activeCount => _issues.where(_isActive).length;
  int get _criticalCount =>
      _issues.where((i) => (i['priority'] ?? '').toString().toLowerCase() == 'critical').length;

  // ─── Helpers ────────────────────────────────────────────────────────────────

  Color _priorityColor(String? p) {
    switch ((p ?? '').toLowerCase()) {
      case 'critical': return const Color(0xFF7C3AED);
      case 'high':     return const Color(0xFFEF4444);
      case 'medium':   return const Color(0xFFF59E0B);
      case 'low':      return const Color(0xFF10B981);
      default:         return const Color(0xFF6B7280);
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
        title: const Text('Resolve Issue?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        content: const Text('Mark this health issue as resolved?',
            style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: const Text('Resolve', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await HealthManagementService.resolveIssue(id);
      _loadIssues();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Issue resolved successfully'),
            backgroundColor: Color(0xFF10B981)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Failed to resolve issue'),
            backgroundColor: Color(0xFFEF4444)));
      }
    }
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Health Issues',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF15803D), size: 24),
            tooltip: 'Report Issue',
            onPressed: () async {
              await context.push('/health/report-issue');
              _loadIssues();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF6B7280)),
            onPressed: _loadIssues,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)))
          : Column(
              children: [
                _buildStatsRow(),
                _buildFilterTabs(),
                _buildPriorityFilter(),
                Expanded(
                  child: filtered.isEmpty
                      ? _buildEmpty()
                      : RefreshIndicator(
                          onRefresh: _loadIssues,
                          color: const Color(0xFF15803D),
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) => _buildCard(filtered[i]),
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  // ─── Stats Row ──────────────────────────────────────────────────────────────

  Widget _buildStatsRow() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          _stat('Total', '${_issues.length}', const Color(0xFF2563EB)),
          const SizedBox(width: 10),
          _stat('Active', '$_activeCount', const Color(0xFFDC2626)),
          const SizedBox(width: 10),
          _stat('Critical', '$_criticalCount', const Color(0xFF7C3AED)),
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
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
      ]),
    ),
  );

  // ─── Filter Tabs ────────────────────────────────────────────────────────────

  Widget _buildFilterTabs() {
    const tabs = ['All', 'Active', 'Resolved'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: tabs.map((t) {
          final active = _statusFilter == t;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _statusFilter = t),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFF15803D) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(t,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600,
                      color: active ? Colors.white : const Color(0xFF6B7280),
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
      color: const Color(0xFFF8FAFC),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: priorities.map((p) {
          final active = _priorityFilter == p;
          final color = p == 'All' ? const Color(0xFF6B7280) : _priorityColor(p);
          return GestureDetector(
            onTap: () => setState(() => _priorityFilter = p),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: active ? color : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? color : const Color(0xFFE5E7EB)),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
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
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 3),
                          Text('$issueType · Cow $cowTag',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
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
                            color: active ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(active ? 'Active' : 'Resolved',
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
                      style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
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
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFF3F4F6)))),
            child: Row(
              children: [
                _actionBtn(
                  Icons.visibility_outlined, 'View Details',
                  () => Navigator.of(context, rootNavigator: true)
                      .push(MaterialPageRoute(
                        builder: (_) => HealthIssueDetailScreen(issueId: issue['id'].toString()),
                      ))
                      .then((_) => _loadIssues()),
                ),
                if (active) ...[
                  _vDivider(),
                  _actionBtn(
                    Icons.check_circle_outline, 'Resolve',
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

  Widget _vDivider() => const SizedBox(
      width: 1, height: 40, child: VerticalDivider(thickness: 1, color: Color(0xFFF3F4F6)));

  // ─── Empty ──────────────────────────────────────────────────────────────────

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4), shape: BoxShape.circle),
            child: const Icon(Icons.health_and_safety, size: 40, color: Color(0xFF15803D)),
          ),
          const SizedBox(height: 20),
          Text(
            _statusFilter == 'All' ? 'No health issues recorded' : 'No ${_statusFilter.toLowerCase()} issues',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          const Text('Tap + to report a health issue',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              await context.push('/health/report-issue');
              _loadIssues();
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Report Issue'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF15803D),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
