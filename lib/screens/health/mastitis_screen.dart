import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import '../../services/mastitis_service.dart';

class MastitisScreen extends StatefulWidget {
  const MastitisScreen({super.key});

  @override
  State<MastitisScreen> createState() => _MastitisScreenState();
}

class _MastitisScreenState extends State<MastitisScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  late TabController _tabs;
  final _searchCtrl = TextEditingController();
  String _filter = 'all';

  List<Map<String, dynamic>> get _active =>
      _all.where((r) => r['resolved_date'] == null).toList();
  List<Map<String, dynamic>> get _resolved =>
      _all.where((r) => r['resolved_date'] != null).toList();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final search = _searchCtrl.text.trim();
    final data = await MastitisService.getMastitisRecords(
      cowTag: search.isNotEmpty ? search : null,
    );
    if (!mounted) return;
    setState(() {
      _all = data;
      _loading = false;
    });
  }

  // ─── Severity helpers ──────────────────────────────────────────────────────

  Color _severityBg(String? s) {
    switch (s) {
      case 'subclinical': return const Color(0xFFDBEAFE);
      case 'moderate': return const Color(0xFFFFEDD5);
      case 'severe': return const Color(0xFFFEE2E2);
      default: return const Color(0xFFFEF3C7);
    }
  }

  Color _severityColor(String? s) {
    switch (s) {
      case 'subclinical': return const Color(0xFF2563EB);
      case 'moderate': return const Color(0xFFEA580C);
      case 'severe': return const Color(0xFFDC2626);
      default: return const Color(0xFFD97706);
    }
  }

  IconData _severityIcon(String? s) {
    switch (s) {
      case 'subclinical': return Icons.warning_outlined;
      case 'moderate': return Icons.warning;
      case 'severe': return Icons.dangerous;
      default: return Icons.warning_amber_rounded;
    }
  }

  String _fmt(dynamic v) {
    if (v == null) return '-';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(v.toString()));
    } catch (_) {
      return v.toString();
    }
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _showReportDialog() async {
    String cowTag = '';
    final notesCtrl = TextEditingController();
    DateTime detectionDate = DateTime.now();
    String severity = 'mild';
    String detectionMethod = 'visual';
    bool treatmentStarted = false;
    List<String> quarters = [];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Future<void> pickDate() async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: detectionDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (picked != null) setS(() => detectionDate = picked);
          }

          void toggleQuarter(String q) {
            if (q == 'All') {
              setS(() {
                if (quarters.length == 4) {
                  quarters = [];
                } else {
                  quarters = ['LF', 'LR', 'RF', 'RR'];
                }
              });
            } else {
              setS(() {
                if (quarters.contains(q)) {
                  quarters.remove(q);
                } else {
                  quarters.add(q);
                }
              });
            }
          }

          bool allSelected = quarters.length == 4;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text(
              'Report Mastitis Case',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CowTagAutocomplete(
                      onSelected: (tag) => cowTag = tag,
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFD1D5DB)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: Color(0xFF6B7280)),
                            const SizedBox(width: 8),
                            Text(
                              'Detection Date *: ${DateFormat('dd MMM yyyy').format(detectionDate)}',
                              style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: severity,
                      decoration: InputDecoration(
                        labelText: 'Severity',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'subclinical', child: Text('Subclinical')),
                        DropdownMenuItem(value: 'mild', child: Text('Mild')),
                        DropdownMenuItem(value: 'moderate', child: Text('Moderate')),
                        DropdownMenuItem(value: 'severe', child: Text('Severe')),
                      ],
                      onChanged: (v) => setS(() => severity = v ?? 'mild'),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Quarters Affected',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ...['LF', 'LR', 'RF', 'RR'].map((q) => FilterChip(
                          label: Text(q),
                          selected: quarters.contains(q),
                          onSelected: (_) => toggleQuarter(q),
                          selectedColor: const Color(0xFFDC2626).withValues(alpha: 0.15),
                          checkmarkColor: const Color(0xFFDC2626),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: quarters.contains(q)
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF6B7280),
                          ),
                        )),
                        FilterChip(
                          label: const Text('All'),
                          selected: allSelected,
                          onSelected: (_) => toggleQuarter('All'),
                          selectedColor: const Color(0xFFDC2626).withValues(alpha: 0.15),
                          checkmarkColor: const Color(0xFFDC2626),
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: allSelected ? const Color(0xFFDC2626) : const Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: detectionMethod,
                      decoration: InputDecoration(
                        labelText: 'Detection Method',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'visual', child: Text('Visual')),
                        DropdownMenuItem(value: 'clinical_signs', child: Text('Clinical Signs')),
                        DropdownMenuItem(value: 'CMT', child: Text('CMT Test')),
                        DropdownMenuItem(value: 'SCC', child: Text('SCC High')),
                      ],
                      onChanged: (v) {
                        setS(() {
                          detectionMethod = v ?? 'visual';
                          if (detectionMethod == 'SCC') {
                            severity = 'severe';
                          } else if (detectionMethod == 'CMT') {
                            treatmentStarted = true;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Treatment Started',
                          style: TextStyle(fontSize: 14, color: Color(0xFF374151)),
                        ),
                        Switch(
                          value: treatmentStarted,
                          onChanged: (v) => setS(() => treatmentStarted = v),
                          activeColor: const Color(0xFF16A34A),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Notes (optional)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (cowTag.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Cow tag is required'), backgroundColor: Color(0xFFDC2626)),
                    );
                    return;
                  }
                  Navigator.pop(ctx);
                  try {
                    await MastitisService.addMastitisRecord({
                      'cow_tag': cowTag,
                      'detection_date': DateFormat('yyyy-MM-dd').format(detectionDate),
                      'severity': severity,
                      'quarters_affected': quarters.join(','),
                      'detection_method': detectionMethod,
                      'treatment_started': treatmentStarted,
                      'notes': notesCtrl.text.trim(),
                    });
                    _load();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Mastitis case reported'), backgroundColor: Color(0xFF16A34A)),
                    );
                  } catch (_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to report case'), backgroundColor: Color(0xFFDC2626)),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Report'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showResolveDialog(Map<String, dynamic> record) async {
    final cowTag = record['cow_tag']?.toString() ?? '-';
    DateTime resolvedDate = DateTime.now();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Future<void> pickDate() async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: resolvedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (picked != null) setS(() => resolvedDate = picked);
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text(
              'Mark as Resolved',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mark $cowTag mastitis case as resolved?',
                  style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: pickDate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFD1D5DB)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 16, color: Color(0xFF6B7280)),
                        const SizedBox(width: 8),
                        Text(
                          'Resolved Date: ${DateFormat('dd MMM yyyy').format(resolvedDate)}',
                          style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await MastitisService.markResolved(
                      record['id'].toString(),
                      DateFormat('yyyy-MM-dd').format(resolvedDate),
                    );
                    _load();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Case marked as resolved'), backgroundColor: Color(0xFF16A34A)),
                    );
                  } catch (_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to update record'), backgroundColor: Color(0xFFDC2626)),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Confirm'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteRecord(Map<String, dynamic> record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Delete Record?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        content: const Text('This action cannot be undone.',
            style: TextStyle(fontSize: 14, color: Color(0xFF6B7280))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF6B7280))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await MastitisService.deleteMastitisRecord(record['id'].toString());
      _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Record deleted'), backgroundColor: Color(0xFF6B7280)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to delete record'), backgroundColor: Color(0xFFDC2626)),
      );
    }
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isActiveTab = _tabs.index == 0;
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Mastitis Records',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFDC2626)),
            onPressed: _load,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(96),
          child: Column(
            children: [
              _buildSearchBar(),
              TabBar(
                controller: _tabs,
                labelColor: const Color(0xFFDC2626),
                unselectedLabelColor: const Color(0xFF6B7280),
                indicatorColor: const Color(0xFFDC2626),
                indicatorWeight: 2.5,
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                tabs: [
                  Tab(text: 'Active (${_active.length})'),
                  Tab(text: 'Resolved (${_resolved.length})'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : TabBarView(
              controller: _tabs,
              children: [
                _buildList(_active, isActive: true),
                _buildList(_resolved, isActive: false),
              ],
            ),
      floatingActionButton: isActiveTab
          ? FloatingActionButton.extended(
              onPressed: _showReportDialog,
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Report Case', style: TextStyle(fontWeight: FontWeight.w600)),
            )
          : null,
    );
  }

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'Search by cow tag...',
          hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
          prefixIcon: const Icon(Icons.search, color: Color(0xFF9CA3AF), size: 20),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18, color: Color(0xFF9CA3AF)),
                  onPressed: () {
                    _searchCtrl.clear();
                    _load();
                  },
                )
              : null,
          filled: true,
          fillColor: const Color(0xFFF1F5F9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        onSubmitted: (_) => _load(),
        onChanged: (v) {
          setState(() {});
          if (v.isEmpty) _load();
        },
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items, {required bool isActive}) {
    if (items.isEmpty) return _buildEmpty(isActive: isActive);
    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFDC2626),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        itemCount: items.length,
        itemBuilder: (_, i) => _buildCard(items[i], isActive: isActive),
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> record, {required bool isActive}) {
    final severity = record['severity']?.toString();
    final cowTag = record['cow_tag']?.toString() ?? '-';
    final detectionDate = _fmt(record['detection_date']);
    final detectionMethod = record['detection_method']?.toString();
    final treatmentStarted = record['treatment_started'] == true ||
        record['treatment_started'].toString() == 'true' ||
        record['treatment_started'].toString() == '1';
    final quartersRaw = record['quarters_affected']?.toString() ?? '';
    final quarters = quartersRaw.isNotEmpty
        ? quartersRaw.split(',').map((q) => q.trim()).where((q) => q.isNotEmpty).toList()
        : <String>[];
    final notes = record['notes']?.toString() ?? '';
    final resolvedDate = record['resolved_date'];

    final sevBg = _severityBg(severity);
    final sevColor = _severityColor(severity);
    final sevIcon = _severityIcon(severity);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isActive ? Colors.white : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? const Color(0xFFE5E7EB) : const Color(0xFFD1D5DB),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isActive ? sevBg : sevBg.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    sevIcon,
                    color: isActive ? sevColor : sevColor.withValues(alpha: 0.6),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cowTag,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: isActive ? const Color(0xFF111827) : const Color(0xFF6B7280),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Detected: $detectionDate',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: isActive ? const Color(0xFF9CA3AF) : const Color(0xFFD1D5DB),
                    size: 20,
                  ),
                  onPressed: () => _deleteRecord(record),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Severity chip + detection method chip
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _chip(
                  MastitisService.severityLabel(severity),
                  color: sevColor,
                  bg: sevBg,
                  muted: !isActive,
                ),
                _chip(
                  MastitisService.detectionLabel(detectionMethod),
                  color: const Color(0xFF6B7280),
                  bg: const Color(0xFFF3F4F6),
                  muted: !isActive,
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Quarters row
            Row(
              children: [
                const Text(
                  'Quarters: ',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                ),
                ...['LF', 'LR', 'RF', 'RR'].map((q) {
                  final affected = quarters.contains(q);
                  return Container(
                    margin: const EdgeInsets.only(right: 5),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: affected
                          ? (isActive
                              ? const Color(0xFFDC2626).withValues(alpha: 0.1)
                              : const Color(0xFFDC2626).withValues(alpha: 0.05))
                          : const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: affected
                            ? (isActive
                                ? const Color(0xFFDC2626).withValues(alpha: 0.4)
                                : const Color(0xFFDC2626).withValues(alpha: 0.2))
                            : const Color(0xFFE5E7EB),
                      ),
                    ),
                    child: Text(
                      q,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: affected
                            ? (isActive ? const Color(0xFFDC2626) : const Color(0xFFDC2626).withValues(alpha: 0.6))
                            : const Color(0xFF9CA3AF),
                      ),
                    ),
                  );
                }),
              ],
            ),

            const SizedBox(height: 10),

            // Treatment status
            Row(
              children: [
                treatmentStarted
                    ? _chip('Treatment Started',
                        color: const Color(0xFF16A34A),
                        bg: const Color(0xFFDCFCE7),
                        muted: !isActive)
                    : _chip('No Treatment',
                        color: const Color(0xFFDC2626),
                        bg: const Color(0xFFFEE2E2),
                        muted: !isActive),
                if (!isActive && resolvedDate != null) ...[
                  const SizedBox(width: 6),
                  _chip(
                    'Resolved: ${_fmt(resolvedDate)}',
                    color: const Color(0xFF16A34A),
                    bg: const Color(0xFFDCFCE7),
                    muted: false,
                  ),
                ],
              ],
            ),

            if (notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                notes,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],

            if (isActive) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showResolveDialog(record),
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: const Text('Mark Resolved', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF16A34A),
                    side: const BorderSide(color: Color(0xFF16A34A)),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, {required Color color, required Color bg, bool muted = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: muted ? bg.withValues(alpha: 0.5) : bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: muted ? color.withValues(alpha: 0.2) : color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: muted ? color.withValues(alpha: 0.6) : color,
        ),
      ),
    );
  }

  // ─── Empty states ──────────────────────────────────────────────────────────

  Widget _buildEmpty({required bool isActive}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: isActive
                  ? const Color(0xFFFEE2E2)
                  : const Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isActive ? Icons.medical_services_outlined : Icons.check_circle_outline,
              size: 38,
              color: isActive ? const Color(0xFFDC2626) : const Color(0xFF16A34A),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            isActive ? 'No active mastitis cases' : 'No resolved cases yet.',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E293B),
            ),
          ),
          if (isActive) ...[
            const SizedBox(height: 8),
            const Text(
              'Great! Your herd is healthy.',
              style: TextStyle(fontSize: 14, color: Color(0xFF6B7280)),
            ),
          ],
        ],
      ),
    );
  }
}
