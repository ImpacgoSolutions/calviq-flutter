// lib/screens/health/vet_visit_screen.dart
// Veterinary Visit Management — list + add/edit form

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/vet_visit_service.dart';

class VetVisitScreen extends StatefulWidget {
  const VetVisitScreen({super.key});

  @override
  State<VetVisitScreen> createState() => _VetVisitScreenState();
}

class _VetVisitScreenState extends State<VetVisitScreen> {
  List<Map<String, dynamic>> _visits = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadVisits();
  }

  Future<void> _loadVisits() async {
    setState(() => _loading = true);
    final data = await VetVisitService.getVetVisits();
    if (mounted) setState(() { _visits = data; _loading = false; });
  }

  // ─── Stats ───────────────────────────────────────────────────────────────

  double get _totalCostThisMonth {
    final now = DateTime.now();
    return _visits.fold(0.0, (sum, v) {
      final d = _parseDate(v['visit_date']);
      if (d != null && d.year == now.year && d.month == now.month) {
        return sum + _toDouble(v['cost']);
      }
      return sum;
    });
  }

  int get _visitsThisMonth {
    final now = DateTime.now();
    return _visits.where((v) {
      final d = _parseDate(v['visit_date']);
      return d != null && d.year == now.year && d.month == now.month;
    }).length;
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    try { return DateTime.parse(v.toString()); } catch (_) { return null; }
  }

  double _toDouble(dynamic v) {
    if (v == null) return 0;
    return double.tryParse(v.toString()) ?? 0;
  }

  String _fmtDate(dynamic v) {
    final d = _parseDate(v);
    if (d == null) return '-';
    return DateFormat('dd MMM yyyy').format(d);
  }

  String _relativeDate(dynamic v) {
    final d = _parseDate(v);
    if (d == null) return '-';
    final diff = DateTime.now().difference(d).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 7) return '$diff days ago';
    return _fmtDate(v);
  }

  List<String> _getCowsSeen(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String && raw.isNotEmpty) {
      final cleaned = raw.replaceAll(RegExp(r'[{}\"]'), '');
      return cleaned.split(',').where((s) => s.trim().isNotEmpty).toList();
    }
    return [];
  }

  // ─── Delete ──────────────────────────────────────────────────────────────

  Future<void> _deleteVisit(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Visit?'),
        content: const Text('This visit record will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await VetVisitService.deleteVetVisit(id);
      _loadVisits();
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Vet Visit Management',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF6B7280)),
            onPressed: _loadVisits,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showVisitForm(context),
        backgroundColor: const Color(0xFF7C3AED),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Log Visit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : RefreshIndicator(
              onRefresh: _loadVisits,
              color: const Color(0xFF7C3AED),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildStatsRow()),
                  if (_visits.isEmpty)
                    SliverFillRemaining(child: _buildEmpty())
                  else
                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, i) => _buildVisitCard(_visits[i]),
                        childCount: _visits.length,
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
    );
  }

  Widget _buildStatsRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Expanded(child: _statCard('Visits This Month', '$_visitsThisMonth', Icons.event_available, const Color(0xFF7C3AED))),
          const SizedBox(width: 12),
          Expanded(child: _statCard('Cost This Month', '₹${_totalCostThisMonth.toStringAsFixed(0)}', Icons.currency_rupee, const Color(0xFF059669))),
          const SizedBox(width: 12),
          Expanded(child: _statCard('Total Records', '${_visits.length}', Icons.folder_open, const Color(0xFF2563EB))),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }

  Widget _buildVisitCard(Map<String, dynamic> v) {
    final cows = _getCowsSeen(v['cows_seen']);
    final hasFollowUp = v['follow_up_date'] != null;
    final followUpDate = _parseDate(v['follow_up_date']);
    final followUpOverdue = hasFollowUp && followUpDate != null && followUpDate.isBefore(DateTime.now());
    final cost = _toDouble(v['cost']);
    final hasPrescription = (v['prescription_text'] ?? '').toString().trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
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
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F3FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.local_hospital, color: Color(0xFF7C3AED), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v['vet_name']?.toString() ?? 'Unknown Vet',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                          const SizedBox(height: 2),
                          Row(children: [
                            const Icon(Icons.calendar_today, size: 13, color: Color(0xFF6B7280)),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(_relativeDate(v['visit_date']),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
                            ),
                            if (v['vet_phone'] != null) ...[
                              const SizedBox(width: 10),
                              const Icon(Icons.phone, size: 13, color: Color(0xFF6B7280)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(v['vet_phone'].toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
                              ),
                            ],
                          ]),
                        ],
                      ),
                    ),
                    if (cost > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFD1FAE5))),
                        child: Text('₹${cost.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF059669))),
                      ),
                  ],
                ),
                if ((v['purpose'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(v['purpose'].toString(),
                      style: const TextStyle(fontSize: 13, color: Color(0xFF374151))),
                ],
                // Tags row
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (cows.isNotEmpty)
                      _chip(Icons.pets, '${cows.length} cow${cows.length > 1 ? 's' : ''}', const Color(0xFF2563EB)),
                    if (hasPrescription)
                      _chip(Icons.receipt_long, 'Prescription', const Color(0xFF7C3AED)),
                    if (hasFollowUp)
                      _chip(
                        Icons.event_repeat,
                        'Follow-up: ${_fmtDate(v['follow_up_date'])}',
                        followUpOverdue ? const Color(0xFFDC2626) : const Color(0xFFF59E0B),
                      ),
                  ],
                ),
                if (cows.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: cows.take(5).map((tag) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6)),
                      child: Text(tag, style: const TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w500)),
                    )).toList()
                      ..addAll(cows.length > 5 ? [Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(6)),
                        child: Text('+${cows.length - 5} more', style: const TextStyle(fontSize: 11, color: Color(0xFF475569))),
                      )] : []),
                  ),
                ],
              ],
            ),
          ),
          // Action bar
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF3F4F6))),
            ),
            child: Row(
              children: [
                _actionBtn(Icons.edit_outlined, 'Edit', () => _showVisitForm(context, existing: v)),
                _divider(),
                _actionBtn(Icons.description_outlined, 'Notes', () => _showNotes(v)),
                _divider(),
                _actionBtn(Icons.delete_outline, 'Delete', () => _deleteVisit(v['id'].toString()),
                    color: const Color(0xFFDC2626)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: 0.3))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _actionBtn(IconData icon, String label, VoidCallback onTap, {Color color = const Color(0xFF6B7280)}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(0),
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
  }

  Widget _divider() => const SizedBox(width: 1, height: 40, child: VerticalDivider(thickness: 1, color: Color(0xFFF3F4F6)));

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
                color: const Color(0xFFF5F3FF), shape: BoxShape.circle),
            child: const Icon(Icons.local_hospital, size: 40, color: Color(0xFF7C3AED)),
          ),
          const SizedBox(height: 20),
          const Text('No vet visits recorded yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
          const SizedBox(height: 8),
          const Text('Tap "Log Visit" to record your first vet visit',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }

  void _showNotes(Map<String, dynamic> v) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${v['vet_name']} — ${_fmtDate(v['visit_date'])}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            const SizedBox(height: 16),
            if ((v['prescription_text'] ?? '').toString().trim().isNotEmpty) ...[
              const Text('PRESCRIPTION', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF7C3AED), letterSpacing: 0.5)),
              const SizedBox(height: 6),
              Text(v['prescription_text'].toString(), style: const TextStyle(fontSize: 14, color: Color(0xFF374151))),
              const SizedBox(height: 14),
            ],
            if ((v['notes'] ?? '').toString().trim().isNotEmpty) ...[
              const Text('NOTES', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6B7280), letterSpacing: 0.5)),
              const SizedBox(height: 6),
              Text(v['notes'].toString(), style: const TextStyle(fontSize: 14, color: Color(0xFF374151))),
            ],
            if ((v['prescription_text'] ?? '').toString().trim().isEmpty &&
                (v['notes'] ?? '').toString().trim().isEmpty)
              const Text('No notes or prescription recorded for this visit.',
                  style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF))),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ─── Add / Edit Form ─────────────────────────────────────────────────────

  Future<void> _showVisitForm(BuildContext context, {Map<String, dynamic>? existing}) async {
    final vetNameCtrl = TextEditingController(text: existing?['vet_name'] ?? '');
    final vetPhoneCtrl = TextEditingController(text: existing?['vet_phone'] ?? '');
    final purposeCtrl = TextEditingController(text: existing?['purpose'] ?? '');
    final cowsCtrl = TextEditingController(
        text: _getCowsSeen(existing?['cows_seen']).join(', '));
    final notesCtrl = TextEditingController(text: existing?['notes'] ?? '');
    final costCtrl = TextEditingController(
        text: existing != null && _toDouble(existing['cost']) > 0
            ? _toDouble(existing['cost']).toStringAsFixed(0)
            : '');
    final prescriptionCtrl = TextEditingController(text: existing?['prescription_text'] ?? '');
    DateTime visitDate = _parseDate(existing?['visit_date']) ?? DateTime.now();
    DateTime? followUpDate = _parseDate(existing?['follow_up_date']);
    bool submitting = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => GestureDetector(
          onTap: () => FocusScope.of(ctx).unfocus(),
          child: Container(
            height: MediaQuery.of(ctx).size.height * 0.92,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Handle
                Container(
                    width: 40, height: 5,
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(3))),
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(color: const Color(0xFFF5F3FF), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.local_hospital, color: Color(0xFF7C3AED), size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text(existing == null ? 'Log Vet Visit' : 'Edit Visit',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                      const Spacer(),
                      IconButton(icon: const Icon(Icons.close, color: Color(0xFF6B7280)), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                ),
                const Divider(height: 20),
                // Form
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _formField('Vet Name *', 'Dr. Sharma', vetNameCtrl, Icons.person),
                        const SizedBox(height: 14),
                        _formField('Phone Number', '+91 98765 43210', vetPhoneCtrl, Icons.phone),
                        const SizedBox(height: 14),
                        // Visit date picker
                        _label('Visit Date *'),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                                context: ctx,
                                initialDate: visitDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2030));
                            if (picked != null) setSheet(() => visitDate = picked);
                          },
                          child: _dateField(visitDate, Icons.calendar_today),
                        ),
                        const SizedBox(height: 14),
                        _formField('Purpose / Reason', 'e.g., Annual health check, Mastitis treatment', purposeCtrl, Icons.assignment, maxLines: 2),
                        const SizedBox(height: 14),
                        _formField('Cows Seen (tag numbers, comma-separated)', 'e.g., T001, T002, T003', cowsCtrl, Icons.pets),
                        const SizedBox(height: 14),
                        _formField('Cost (₹)', '0', costCtrl, Icons.currency_rupee),
                        const SizedBox(height: 14),
                        // Follow-up date picker
                        _label('Follow-up Date (optional)'),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                                context: ctx,
                                initialDate: followUpDate ?? DateTime.now().add(const Duration(days: 7)),
                                firstDate: DateTime.now(),
                                lastDate: DateTime(2030));
                            if (picked != null) setSheet(() => followUpDate = picked);
                          },
                          child: _dateField(followUpDate, Icons.event_repeat, placeholder: 'No follow-up scheduled'),
                        ),
                        if (followUpDate != null)
                          TextButton.icon(
                            onPressed: () => setSheet(() => followUpDate = null),
                            icon: const Icon(Icons.clear, size: 14, color: Color(0xFF6B7280)),
                            label: const Text('Clear follow-up', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                          ),
                        const SizedBox(height: 14),
                        _formField('Prescription / Treatment Notes', 'Record medicines prescribed, doses, instructions...', prescriptionCtrl, Icons.receipt_long, maxLines: 3),
                        const SizedBox(height: 14),
                        _formField('Additional Notes', 'Any observations, follow-up actions...', notesCtrl, Icons.notes, maxLines: 2),
                        const SizedBox(height: 24),
                        // Save button
                        SizedBox(
                          width: double.infinity, height: 52,
                          child: ElevatedButton(
                            onPressed: submitting ? null : () async {
                              if (vetNameCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Vet name is required'), backgroundColor: Color(0xFFDC2626)));
                                return;
                              }
                              setSheet(() => submitting = true);
                              final cowsList = cowsCtrl.text
                                  .split(',')
                                  .map((s) => s.trim())
                                  .where((s) => s.isNotEmpty)
                                  .toList();
                              final body = {
                                'vetName': vetNameCtrl.text.trim(),
                                if (vetPhoneCtrl.text.trim().isNotEmpty) 'vetPhone': vetPhoneCtrl.text.trim(),
                                'visitDate': DateFormat('yyyy-MM-dd').format(visitDate),
                                if (purposeCtrl.text.trim().isNotEmpty) 'purpose': purposeCtrl.text.trim(),
                                'cowsSeen': cowsList,
                                if (costCtrl.text.trim().isNotEmpty) 'cost': double.tryParse(costCtrl.text.trim()) ?? 0,
                                if (followUpDate != null) 'followUpDate': DateFormat('yyyy-MM-dd').format(followUpDate!),
                                if (prescriptionCtrl.text.trim().isNotEmpty) 'prescriptionText': prescriptionCtrl.text.trim(),
                                if (notesCtrl.text.trim().isNotEmpty) 'notes': notesCtrl.text.trim(),
                              };
                              bool ok;
                              if (existing != null) {
                                ok = await VetVisitService.updateVetVisit(existing['id'].toString(), body);
                              } else {
                                ok = (await VetVisitService.createVetVisit(body)) != null;
                              }
                              setSheet(() => submitting = false);
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (ok) {
                                _loadVisits();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                    content: Text(existing == null ? 'Vet visit logged successfully' : 'Visit updated'),
                                    backgroundColor: const Color(0xFF059669),
                                  ));
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF7C3AED),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: submitting
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                : Text(existing == null ? 'Save Visit Record' : 'Update Visit',
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // dispose controllers
    for (final c in [vetNameCtrl, vetPhoneCtrl, purposeCtrl, cowsCtrl, notesCtrl, costCtrl, prescriptionCtrl]) {
      c.dispose();
    }
  }

  Widget _label(String text) => Text(text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151)));

  Widget _formField(String label, String hint, TextEditingController ctrl, IconData icon, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
              color: const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB))),
          child: Row(
            crossAxisAlignment: maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(left: 12, top: maxLines > 1 ? 14 : 0),
                child: Icon(icon, size: 18, color: const Color(0xFF9CA3AF)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: ctrl,
                  maxLines: maxLines,
                  decoration: InputDecoration(
                      hintText: hint,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: maxLines > 1 ? 12 : 14),
                      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF))),
                  style: const TextStyle(fontSize: 14, color: Color(0xFF111827)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dateField(DateTime? date, IconData icon, {String placeholder = ''}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
          color: const Color(0xFFF9FAFB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE5E7EB))),
      child: Row(
        children: [
          Icon(icon, size: 18, color: date != null ? const Color(0xFF7C3AED) : const Color(0xFF9CA3AF)),
          const SizedBox(width: 10),
          Text(
            date != null ? DateFormat('dd MMM yyyy').format(date) : placeholder,
            style: TextStyle(
                fontSize: 14,
                color: date != null ? const Color(0xFF111827) : const Color(0xFF9CA3AF),
                fontWeight: date != null ? FontWeight.w500 : FontWeight.normal),
          ),
          const Spacer(),
          const Icon(Icons.arrow_drop_down, color: Color(0xFF9CA3AF)),
        ],
      ),
    );
  }
}
