import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import 'package:dfms/widgets/staff_dropdown.dart';
import '../../services/bcs_service.dart';

class BcsScreen extends StatefulWidget {
  const BcsScreen({super.key});

  @override
  State<BcsScreen> createState() => _BcsScreenState();
}

class _BcsScreenState extends State<BcsScreen> {
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  // ── Accent colours ───────────────────────────────────────────────────────────
  static const _indigo = Color(0xFF4F46E5);
  static const _indigoBg = Color(0xFFEEF2FF);

  // ── BCS colour helpers ───────────────────────────────────────────────────────
  Color _scoreColor(double score) {
    if (score <= 2.0) return const Color(0xFFDC2626);
    if (score <= 3.0) return const Color(0xFF16A34A);
    if (score <= 4.0) return const Color(0xFFD97706);
    return const Color(0xFFEA580C);
  }

  Color _scoreBg(double score) {
    if (score <= 2.0) return const Color(0xFFFEE2E2);
    if (score <= 3.0) return const Color(0xFFDCFCE7);
    if (score <= 4.0) return const Color(0xFFFEF3C7);
    return const Color(0xFFFFF7ED);
  }

  // ── Lifecycle ────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await BcsService.getBcsRecords(
      cowTag: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _records = data;
      _loading = false;
    });
  }

  // ── Herd overview computations ───────────────────────────────────────────────
  double get _averageBcs {
    if (_records.isEmpty) return 0;
    double sum = 0;
    for (final r in _records) {
      sum += _parseScore(r['score']);
    }
    return sum / _records.length;
  }

  int _categoryCount(String category) => _records.where((r) {
        return BcsService.bcsCategory(_parseScore(r['score'])) == category;
      }).length;

  double _parseScore(dynamic raw) {
    if (raw == null) return 0;
    return double.tryParse(raw.toString()) ?? 0;
  }

  // ── Build ────────────────────────────────────────────────────────────────────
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
        title: const Text(
          'Body Condition Scoring',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _indigo),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showRecordDialog,
        backgroundColor: _indigo,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Record BCS',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          _overviewStrip(),
          _searchBar(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  // ── Herd overview strip ──────────────────────────────────────────────────────
  Widget _overviewStrip() {
    final avg = _averageBcs;
    final avgText = avg == 0 ? '—' : avg.toStringAsFixed(1);

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Average BCS
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                color: _indigoBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(
                    avgText,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: _indigo,
                    ),
                  ),
                  const Text(
                    'Avg BCS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _indigo,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _categoryChip('Thin', _categoryCount('Thin'),
              const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
          const SizedBox(width: 6),
          _categoryChip('Optimal', _categoryCount('Optimal'),
              const Color(0xFF16A34A), const Color(0xFFDCFCE7)),
          const SizedBox(width: 6),
          _categoryChip('Heavy', _categoryCount('Heavy'),
              const Color(0xFFD97706), const Color(0xFFFEF3C7)),
          const SizedBox(width: 6),
          _categoryChip('Obese', _categoryCount('Obese'),
              const Color(0xFFEA580C), const Color(0xFFFFF7ED)),
        ],
      ),
    );
  }

  Widget _categoryChip(
      String label, int count, Color textColor, Color bgColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Search bar ───────────────────────────────────────────────────────────────
  Widget _searchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'Search by cow tag…',
          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF94A3B8)),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18, color: Color(0xFF94A3B8)),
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
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        onSubmitted: (_) => _load(),
        textInputAction: TextInputAction.search,
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────────
  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: _indigo),
      );
    }
    if (_records.isEmpty) return _emptyState();

    return RefreshIndicator(
      color: _indigo,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: _records.length,
        itemBuilder: (_, i) => _card(_records[i]),
      ),
    );
  }

  // ── BCS record card ──────────────────────────────────────────────────────────
  Widget _card(Map<String, dynamic> record) {
    final score = _parseScore(record['score']);
    final scoreColor = _scoreColor(score);
    final scoreBg = _scoreBg(score);
    final category = BcsService.bcsCategory(score);
    final tag = record['cow_tag']?.toString() ?? '—';
    final id = record['id']?.toString() ?? '';
    final stage = record['stage']?.toString();
    final assessedBy = record['assessed_by']?.toString();
    final notes = record['notes']?.toString();
    final dateStr = _fmtDate(record['assessment_date'] ?? record['date']);
    final scoreDisplay = score == score.roundToDouble()
        ? score.toStringAsFixed(1)
        : score.toStringAsFixed(2);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Score circle
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scoreBg,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  scoreDisplay,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: scoreColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tag,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      // Delete button
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Color(0xFFDC2626), size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _deleteConfirm(id, tag),
                      ),
                    ],
                  ),
                  if (dateStr.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      // Category chip
                      _chip(category, scoreColor, scoreBg),
                      // Stage chip
                      if (stage != null && stage.isNotEmpty)
                        _chip(
                          BcsService.stageLabel(stage),
                          const Color(0xFF475569),
                          const Color(0xFFF1F5F9),
                        ),
                    ],
                  ),
                  if (assessedBy != null && assessedBy.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'By: $assessedBy',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF94A3B8)),
                    ),
                  ],
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      notes,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }

  // ── Record BCS dialog ────────────────────────────────────────────────────────
  void _showRecordDialog() {
    String cowTag = '';
    String assessedBy = '';
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
        text: DateFormat('dd MMM yyyy').format(DateTime.now()));

    DateTime assessmentDate = DateTime.now();
    double score = 3.0;
    String stage = 'general';

    const stages = [
      ('general', 'General'),
      ('late_dry', 'Late Dry'),
      ('early_lactation', 'Early Lactation'),
      ('mid_lactation', 'Mid Lactation'),
      ('late_lactation', 'Late Lactation'),
      ('breeding', 'Breeding'),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          final roundedScore = (score * 4).round() / 4;
          final scoreColor = _scoreColor(roundedScore);
          final category = BcsService.bcsCategory(roundedScore);
          final scoreDisplay = roundedScore == roundedScore.roundToDouble()
              ? roundedScore.toStringAsFixed(1)
              : roundedScore.toStringAsFixed(2);

          return AlertDialog(
            title: const Text(
              'Record BCS',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cow tag
                  CowTagAutocomplete(
                    onSelected: (tag) => setSt(() => cowTag = tag),
                  ),
                  const SizedBox(height: 12),
                  // Assessment date
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: assessmentDate,
                        firstDate: DateTime(2020),
                        lastDate:
                            DateTime.now().add(const Duration(days: 1)),
                        builder: (c, child) => Theme(
                          data: Theme.of(c).copyWith(
                            colorScheme: const ColorScheme.light(
                                primary: _indigo),
                          ),
                          child: child!,
                        ),
                      );
                      if (picked != null) {
                        setSt(() {
                          assessmentDate = picked;
                          dateCtrl.text =
                              DateFormat('dd MMM yyyy').format(picked);
                        });
                      }
                    },
                    child: IgnorePointer(
                      child: _tf(
                        dateCtrl,
                        'Assessment Date*',
                        suffix: const Icon(Icons.calendar_today_outlined,
                            size: 18, color: Color(0xFF64748B)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Score slider
                  const Text(
                    'BCS Score*',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      scoreDisplay,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: scoreColor,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      category,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scoreColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Slider(
                    min: 1.0,
                    max: 5.0,
                    divisions: 16,
                    value: score,
                    activeColor: scoreColor,
                    inactiveColor: scoreColor.withValues(alpha: 0.2),
                    onChanged: (v) => setSt(() => score = v),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('1.0',
                          style: TextStyle(
                              fontSize: 11, color: Color(0xFF94A3B8))),
                      Text('5.0',
                          style: TextStyle(
                              fontSize: 11, color: Color(0xFF94A3B8))),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Stage dropdown
                  DropdownButtonFormField<String>(
                    value: stage,
                    decoration: const InputDecoration(
                      labelText: 'Stage',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: stages
                        .map((s) => DropdownMenuItem(
                              value: s.$1,
                              child: Text(s.$2,
                                  style: const TextStyle(fontSize: 14)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSt(() => stage = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  // Assessed by
                  StaffDropdown(
                    label: 'Assessed By',
                    onChanged: (name) => setSt(() => assessedBy = name ?? ''),
                    includeNoneOption: true,
                  ),
                  const SizedBox(height: 12),
                  // Notes
                  _tf(notesCtrl, 'Notes (optional)', maxLines: 3),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _indigo,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (cowTag.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                          content: Text('Cow tag is required')),
                    );
                    return;
                  }
                  final roundedFinal = (score * 4).round() / 4;
                  Navigator.pop(ctx);
                  await BcsService.addBcsRecord({
                    'cow_tag': cowTag.trim(),
                    'assessment_date':
                        DateFormat('yyyy-MM-dd').format(assessmentDate),
                    'score': roundedFinal.toStringAsFixed(2),
                    'stage': stage,
                    if (assessedBy.trim().isNotEmpty)
                      'assessed_by': assessedBy.trim(),
                    if (notesCtrl.text.trim().isNotEmpty)
                      'notes': notesCtrl.text.trim(),
                  });
                  if (!mounted) return;
                  if (roundedFinal <= 2.0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'Low BCS alert — consider nutritional review for this cow.'),
                        backgroundColor: Color(0xFFDC2626),
                      ),
                    );
                  } else if (roundedFinal >= 4.5) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'High BCS — monitor for metabolic risk.'),
                        backgroundColor: Color(0xFFD97706),
                      ),
                    );
                  }
                  _load();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Delete confirmation ──────────────────────────────────────────────────────
  Future<void> _deleteConfirm(String id, String tag) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete BCS Record'),
            content:
                Text('Delete the BCS record for $tag? This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete',
                    style: TextStyle(color: Color(0xFFDC2626))),
              ),
            ],
          ),
        ) ??
        false;

    if (ok) {
      await BcsService.deleteBcsRecord(id);
      if (!mounted) return;
      _load();
    }
  }

  // ── Empty state ──────────────────────────────────────────────────────────────
  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _indigoBg,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.monitor_weight_outlined,
                  size: 40, color: _indigo),
            ),
            const SizedBox(height: 20),
            const Text(
              'No BCS records yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap + to record a body condition score.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────
  Widget _tf(
    TextEditingController c,
    String label, {
    int maxLines = 1,
    Widget? suffix,
  }) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        suffixIcon: suffix,
      ),
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }
}
