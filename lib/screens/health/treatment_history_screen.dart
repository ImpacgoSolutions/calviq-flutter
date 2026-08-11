// lib/screens/health/treatment_history_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/treatment_api_service.dart';

class TreatmentHistoryScreen extends StatefulWidget {
  const TreatmentHistoryScreen({super.key});

  @override
  State<TreatmentHistoryScreen> createState() => _TreatmentHistoryScreenState();
}

class _TreatmentHistoryScreenState extends State<TreatmentHistoryScreen> {
  List<Map<String, dynamic>> _treatments = [];
  bool _loading = true;
  String _filter = 'All'; // All | Follow-up | Completed
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadTreatments();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTreatments() async {
    setState(() => _loading = true);
    final data = await TreatmentApiService.getAllTreatments();
    if (mounted) setState(() { _treatments = data; _loading = false; });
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

  List<Map<String, dynamic>> get _filtered {
    return _treatments.where((t) {
      if (_filter == 'Follow-up' && !_requiresFollowup(t)) return false;
      if (_filter == 'Completed' && _requiresFollowup(t)) return false;
      if (_searchQuery.isNotEmpty) {
        final tag = (t['cow_tag'] ?? '').toString().toLowerCase();
        final med = (t['medication_name'] ?? '').toString().toLowerCase();
        final q = _searchQuery.toLowerCase();
        if (!tag.contains(q) && !med.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  int get _followupCount => _treatments.where(_requiresFollowup).length;
  int get _withdrawalCount => _treatments.where(_isWithdrawalActive).length;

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
        title: const Text('Delete Treatment?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        content: Text('Delete "$label" record? This cannot be undone.',
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280)))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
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
            const SnackBar(content: Text('Treatment deleted'), backgroundColor: Color(0xFF10B981)));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to delete'), backgroundColor: Color(0xFFEF4444)));
      }
    }
  }

  Future<void> _markFollowUpDone(String id) async {
    final ok = await TreatmentApiService.markFollowUpComplete(id);
    if (mounted) {
      if (ok) {
        _loadTreatments();
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Follow-up marked complete'), backgroundColor: Color(0xFF10B981)));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to update'), backgroundColor: Color(0xFFEF4444)));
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
        title: const Text('Treatment History',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: Color(0xFF2563EB), size: 24),
            tooltip: 'Add Treatment',
            onPressed: () async {
              await context.push('/health/add-treatment');
              _loadTreatments();
            },
          ),
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF6B7280)), onPressed: _loadTreatments),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
          : Column(
              children: [
                _buildStatsRow(),
                _buildSearchBar(),
                _buildFilterTabs(),
                Expanded(
                  child: filtered.isEmpty
                      ? _buildEmpty()
                      : RefreshIndicator(
                          onRefresh: _loadTreatments,
                          color: const Color(0xFF2563EB),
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
          _stat('Total', '${_treatments.length}', const Color(0xFF2563EB)),
          const SizedBox(width: 10),
          _stat('Follow-up', '$_followupCount', const Color(0xFFF59E0B)),
          const SizedBox(width: 10),
          _stat('Withdrawal', '$_withdrawalCount', const Color(0xFFDC2626)),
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

  // ─── Search ─────────────────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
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
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: const InputDecoration(
                  hintText: 'Search by cow tag or medication…',
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                  hintStyle: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                ),
                style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: Color(0xFF94A3B8)),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _searchQuery = '');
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
    const colors = [Color(0xFF2563EB), Color(0xFFF59E0B), Color(0xFF10B981)];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final active = _filter == tabs[i];
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _filter = tabs[i]),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: active ? colors[i] : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(tabs[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600,
                      color: active ? Colors.white : const Color(0xFF6B7280),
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
                // Header row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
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
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827)),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 3),
                          Text('$treatType · Cow $cowTag',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                        ],
                      ),
                    ),
                    if (cost > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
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
                  Text('Diagnosis: $diagnosis',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF374151)),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 10),
                // Info chips
                Wrap(
                  spacing: 6, runSpacing: 6,
                  children: [
                    _chip(Icons.calendar_today, _relDate(date), const Color(0xFF6B7280)),
                    if (vetName.isNotEmpty)
                      _chip(Icons.person, vetName, const Color(0xFF7C3AED)),
                    if (batchNo.isNotEmpty)
                      _chip(Icons.qr_code_2, 'Batch: $batchNo', const Color(0xFF6B7280)),
                    if (withdrawal)
                      _chip(Icons.timer_off, 'Withdrawal until ${_fmtDate(withdrawalEnds)}', const Color(0xFFDC2626)),
                    if (followup && nextDate != null)
                      _chip(Icons.event_repeat, 'Follow-up: ${_fmtDate(nextDate)}', const Color(0xFFF59E0B)),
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
                if (followup) ...[
                  _actionBtn(
                    Icons.check_circle_outline, 'Follow-up Done',
                    () => _markFollowUpDone(t['id'].toString()),
                    color: const Color(0xFF10B981),
                  ),
                  _vDivider(),
                ],
                _actionBtn(
                  Icons.delete_outline, 'Delete',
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
            decoration: BoxDecoration(color: const Color(0xFFEFF6FF), shape: BoxShape.circle),
            child: const Icon(Icons.medication, size: 40, color: Color(0xFF2563EB)),
          ),
          const SizedBox(height: 20),
          Text(
            _filter == 'All'
                ? (_searchQuery.isNotEmpty ? 'No results for "$_searchQuery"' : 'No treatments recorded')
                : 'No ${_filter.toLowerCase()} treatments',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          const Text('Tap + to add a treatment record',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              await context.push('/health/add-treatment');
              _loadTreatments();
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add Treatment'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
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
