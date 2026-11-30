import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import '../../services/bcs_service.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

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
    if (score <= 2.0) return context.errorBgColor;
    if (score <= 3.0) return context.successBorderColor;
    if (score <= 4.0) return context.warningBgColor;
    return context.amberBgColor;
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
    try {
      final data = await BcsService.getHerdBcs();
      if (mounted) setState(() { _records = data; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  // ── Herd overview computations ───────────────────────────────────────────────
  double get _averageBcs {
    if (_records.isEmpty) return 0;
    double sum = 0;
    for (final r in _records) {
      sum += _parseScore(r['bcs_score']);
    }
    return sum / _records.length;
  }

  int _categoryCount(String category) => _records.where((r) {
        return BcsService.bcsCategory(_parseScore(r['bcs_score'])) == category;
      }).length;

  double _parseScore(dynamic raw) {
    if (raw == null) return 0;
    return double.tryParse(raw.toString()) ?? 0;
  }

  // ── Build ────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Body Condition Scoring',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: _indigo),
            tooltip: 'Estimate All Cows',
            onPressed: _showBulkEstimateSheet,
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
      color: context.cardColor,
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
              const Color(0xFFDC2626), context.errorBgColor),
          const SizedBox(width: 6),
          _categoryChip('Optimal', _categoryCount('Optimal'),
              const Color(0xFF16A34A), context.successBorderColor),
          const SizedBox(width: 6),
          _categoryChip('Heavy', _categoryCount('Heavy'),
              const Color(0xFFD97706), context.warningBgColor),
          const SizedBox(width: 6),
          _categoryChip('Obese', _categoryCount('Obese'),
              const Color(0xFFEA580C), context.amberBgColor),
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
      color: context.cardColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Search by cow tag…',
          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF94A3B8)),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, size: 18, color: Color(0xFF94A3B8)),
                  onPressed: () => setState(() { _searchCtrl.clear(); }),
                )
              : null,
          filled: true,
          fillColor: context.neutralBgColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────────
  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _indigo));
    }
    final filter = _searchCtrl.text.trim().toLowerCase();
    final shown = filter.isEmpty
        ? _records
        : _records.where((r) => (r['cow_tag']?.toString() ?? '').toLowerCase().contains(filter)).toList();
    if (shown.isEmpty) return _emptyState();
    return RefreshIndicator(
      color: _indigo,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: shown.length,
        itemBuilder: (_, i) => _card(shown[i]),
      ),
    );
  }

  // ── BCS record card ──────────────────────────────────────────────────────────
  Widget _card(Map<String, dynamic> record) {
    final isEstimated = record['is_estimated'] == true;
    final score = _parseScore(record['bcs_score']);
    final scoreColor = _scoreColor(score);
    final scoreBg = _scoreBg(score);
    final category = BcsService.bcsCategory(score);
    final tag = record['cow_tag']?.toString() ?? '—';
    final recordId = record['record_id']?.toString() ?? '';
    final stage = record['stage']?.toString();
    final assessedBy = record['assessed_by']?.toString();
    final assignTo = record['assign_to']?.toString();
    final notes = record['notes']?.toString();
    final reason = record['reason']?.toString();
    final confidence = record['confidence']?.toString() ?? 'low';
    final dateStr = _fmtDate(record['assessment_date'] ?? record['date']);
    final scoreDisplay = score == score.roundToDouble()
        ? score.toStringAsFixed(1)
        : score.toStringAsFixed(2);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isEstimated
              ? const Color(0xFF818CF8).withValues(alpha: 0.45)
              : context.borderColor,
          width: isEstimated ? 1.5 : 1,
        ),
      ),
      color: isEstimated ? const Color(0xFFF8F9FF) : context.cardColor,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Score circle
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                color: isEstimated ? scoreBg.withValues(alpha: 0.55) : scoreBg,
                shape: BoxShape.circle,
                border: isEstimated
                    ? Border.all(color: scoreColor.withValues(alpha: 0.3))
                    : null,
              ),
              child: Center(
                child: Text(scoreDisplay,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                    color: isEstimated ? scoreColor.withValues(alpha: 0.65) : scoreColor)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(tag, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
                    ),
                    if (isEstimated)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('AI Est.',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _indigo)),
                      )
                    else
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _deleteConfirm(recordId, tag),
                      ),
                  ]),
                  if (dateStr.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(dateStr, style: TextStyle(fontSize: 12, color: context.textSecondary)),
                  ],
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    _chip(category, scoreColor,
                        isEstimated ? scoreBg.withValues(alpha: 0.55) : scoreBg),
                    if (!isEstimated && stage != null && stage.isNotEmpty)
                      _chip(BcsService.stageLabel(stage), const Color(0xFF475569), context.neutralBgColor),
                    if (isEstimated) ...[
                      _chip(
                        confidence == 'high' ? 'High Conf.' : confidence == 'medium' ? 'Med Conf.' : 'Est. Only',
                        confidence == 'high' ? const Color(0xFF16A34A) : confidence == 'medium' ? const Color(0xFFD97706) : const Color(0xFF64748B),
                        confidence == 'high' ? const Color(0xFFDCFCE7) : confidence == 'medium' ? const Color(0xFFFEF3C7) : context.neutralBgColor,
                      ),
                    ],
                  ]),
                  if (!isEstimated && assessedBy != null && assessedBy.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('By: $assessedBy', style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                  ],
                  if (!isEstimated && assignTo != null && assignTo.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('Assigned: $assignTo', style: const TextStyle(fontSize: 11, color: Color(0xFF4F46E5))),
                  ],
                  if (isEstimated && reason != null && reason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(reason, style: TextStyle(fontSize: 11, color: context.textSecondary),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                  if (!isEstimated && notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(notes, style: TextStyle(fontSize: 12, color: context.textSecondary),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                  if (isEstimated) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => _showRecordDialog(initialCowTag: tag, initialScore: score),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: _indigo, borderRadius: BorderRadius.circular(8)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.add, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text('Record BCS', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                        ]),
                      ),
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

  // ── Bulk save estimated records ──────────────────────────────────────────────
  Future<void> _showBulkEstimateSheet() async {
    final estimatedRecs = _records.where((r) => r['is_estimated'] == true).toList();
    if (estimatedRecs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All cows already have recorded BCS scores')),
      );
      return;
    }
    // Map to the format _BulkBcsSheet expects
    final estimates = estimatedRecs.map((r) => <String, dynamic>{
      'bcs': r['bcs_score'],
      'cow_tag': r['cow_tag'],
      'confidence': r['confidence'],
      'reason': r['reason'] ?? r['notes'] ?? '',
      'breed': r['breed'],
      'dim': r['dim'],
      'avg_yield': r['avg_yield_7d'],
    }).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _BulkBcsSheet(
        estimates: estimates,
        onSave: (selected) async {
          Navigator.pop(ctx);
          if (selected.isEmpty) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saving ${selected.length} BCS records…')),
          );
          final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
          int saved = 0;
          for (final e in selected) {
            final bcs = (e['bcs'] as num).toDouble();
            await BcsService.addBcsRecord({
              'cow_tag': e['cow_tag'],
              'assessment_date': today,
              'bcs_score': bcs.toStringAsFixed(2),
              'stage': _stageFromReason(e['reason']?.toString() ?? ''),
              if ((e['reason']?.toString() ?? '').isNotEmpty) 'notes': e['reason'].toString(),
            });
            saved++;
          }
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            content: Text('$saved BCS records saved'),
          ));
          _load();
        },
      ),
    );
  }

  String _stageFromReason(String reason) {
    if (reason.contains('early lactation') || reason.contains('fresh cow')) return 'early_lactation';
    if (reason.contains('mid lactation') || reason.contains('peak milk')) return 'mid_lactation';
    if (reason.contains('late lactation')) return 'late_lactation';
    if (reason.contains('dry') || reason.contains('late dry')) return 'late_dry';
    return 'general';
  }

  // ── Record BCS dialog ────────────────────────────────────────────────────────
  void _showRecordDialog({String? initialCowTag, double initialScore = 3.0}) {
    String cowTag = initialCowTag ?? '';
    String assessedBy = '';
    String assignTo = '';
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
        text: DateFormat('dd MMM yyyy').format(DateTime.now()));

    DateTime assessmentDate = DateTime.now();
    double score = initialScore;
    String stage = 'general';
    bool estimateBusy = false;
    String? estimateNote;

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

          Future<void> runEstimate() async {
            if (cowTag.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Select a cow tag first')),
              );
              return;
            }
            setSt(() { estimateBusy = true; estimateNote = null; });
            try {
              final data = await BcsService.estimateBcs(cowTag);
              if (data['bcs'] != null) {
                final estimated = (data['bcs'] as num).toDouble();
                final confidence = data['confidence']?.toString() ?? 'medium';
                final reason = data['reason']?.toString() ?? '';
                final dim = data['dim'];
                final avgYield = data['avg_yield'];
                setSt(() {
                  score = estimated;
                  estimateBusy = false;
                  estimateNote = '${confidence == 'high' ? '🟢' : confidence == 'medium' ? '🟡' : '🔴'} '
                      'Estimated ${estimated.toStringAsFixed(2)} — $reason'
                      '${dim != null ? ' · ${dim}d DIM' : ''}'
                      '${avgYield != null ? ' · ${avgYield}L/day' : ''}';
                  // Auto-set stage based on DIM
                  if (dim != null) {
                    if (dim <= 45) stage = 'early_lactation';
                    else if (dim <= 150) stage = 'mid_lactation';
                    else if (dim <= 305) stage = 'late_lactation';
                    else stage = 'late_dry';
                  }
                });
              } else {
                setSt(() { estimateBusy = false; estimateNote = '⚠️ Not enough data to estimate'; });
              }
            } catch (_) {
              setSt(() { estimateBusy = false; estimateNote = '⚠️ Estimate failed — check connection'; });
            }
          }

          return AlertDialog(
            title: Text(
              'Record BCS',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cow tag
                  CowTagAutocomplete(
                    initialValue: initialCowTag,
                    onSelected: (tag) => setSt(() { cowTag = tag; estimateNote = null; }),
                    onQrScan: () async {
                      final result = await Navigator.of(context).push<Map<String, dynamic>>(
                        MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                      if (result != null) {
                        final tag = result['tag_number']?.toString() ?? '';
                        setSt(() { cowTag = tag; estimateNote = null; });
                        return tag;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  // Auto Estimate button
                  GestureDetector(
                    onTap: estimateBusy ? null : runEstimate,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: estimateBusy
                              ? [const Color(0xFF94A3B8), const Color(0xFF64748B)]
                              : [const Color(0xFF059669), const Color(0xFF10B981)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: estimateBusy
                          ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              SizedBox(width: 16, height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                              SizedBox(width: 10),
                              Text('Estimating…', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                            ])
                          : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                              SizedBox(width: 8),
                              Text('Auto Estimate BCS', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
                              Spacer(),
                              Text('AI', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                            ]),
                    ),
                  ),
                  if (estimateNote != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF6EE7B7)),
                      ),
                      child: Text(estimateNote!, style: const TextStyle(fontSize: 11, color: Color(0xFF065F46))),
                    ),
                  ],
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
                    onChanged: (name) => setSt(() => assessedBy = name),
                    includeNoneOption: true,
                  ),
                  const SizedBox(height: 12),
                  // Assign to
                  StaffDropdown(
                    label: 'Assign To (Follow-up)',
                    onChanged: (name) => setSt(() => assignTo = name),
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
                    'bcs_score': roundedFinal.toStringAsFixed(2),
                    'stage': stage,
                    if (assessedBy.trim().isNotEmpty)
                      'assessed_by': assessedBy.trim(),
                    if (assignTo.trim().isNotEmpty)
                      'assign_to': assignTo.trim(),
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
    return const EmptyStateWidget(
      icon: Icons.monitor_weight_outlined,
      title: 'No BCS Records',
      subtitle: 'Body condition scoring records for your herd will appear here.',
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

// ── Bulk BCS estimate bottom sheet ───────────────────────────────────────────
class _BulkBcsSheet extends StatefulWidget {
  final List<Map<String, dynamic>> estimates;
  final void Function(List<Map<String, dynamic>>) onSave;
  const _BulkBcsSheet({required this.estimates, required this.onSave});

  @override
  State<_BulkBcsSheet> createState() => _BulkBcsSheetState();
}

class _BulkBcsSheetState extends State<_BulkBcsSheet> {
  late final List<bool> _selected;

  static const _indigo = Color(0xFF4F46E5);

  Color _scoreColor(double s) {
    if (s <= 2.0) return const Color(0xFFDC2626);
    if (s <= 3.0) return const Color(0xFF16A34A);
    if (s <= 4.0) return const Color(0xFFD97706);
    return const Color(0xFFEA580C);
  }

  Color _scoreBg(double s) {
    if (s <= 2.0) return const Color(0xFFFEE2E2);
    if (s <= 3.0) return const Color(0xFFDCFCE7);
    if (s <= 4.0) return const Color(0xFFFEF3C7);
    return const Color(0xFFFFF7ED);
  }

  @override
  void initState() {
    super.initState();
    _selected = List.filled(widget.estimates.length, true);
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selected.where((s) => s).length;
    final allSelected = _selected.every((s) => s);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                        color: Color(0xFFEEF2FF), shape: BoxShape.circle),
                    child: const Icon(Icons.auto_awesome,
                        color: _indigo, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Bulk BCS Estimate',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        Text(
                          '${widget.estimates.length} cows · AI-powered',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      for (int i = 0; i < _selected.length; i++) {
                        _selected[i] = !allSelected;
                      }
                    }),
                    child: Text(
                      allSelected ? 'Deselect All' : 'Select All',
                      style: const TextStyle(color: _indigo, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Estimate list
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                itemCount: widget.estimates.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (ctx, i) {
                  final e = widget.estimates[i];
                  final bcs = (e['bcs'] as num).toDouble();
                  final tag = e['cow_tag']?.toString() ?? '—';
                  final confidence = e['confidence']?.toString() ?? 'low';
                  final reason = e['reason']?.toString() ?? '';
                  final scoreColor = _scoreColor(bcs);
                  final scoreBg = _scoreBg(bcs);
                  final scoreDisplay = bcs == bcs.roundToDouble()
                      ? bcs.toStringAsFixed(1)
                      : bcs.toStringAsFixed(2);

                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: _selected[i]
                            ? _indigo.withValues(alpha: 0.3)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    color: _selected[i]
                        ? const Color(0xFFF8F9FF)
                        : Colors.white,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          setState(() => _selected[i] = !_selected[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _selected[i],
                              onChanged: (v) =>
                                  setState(() => _selected[i] = v ?? false),
                              activeColor: _indigo,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                  color: scoreBg, shape: BoxShape.circle),
                              child: Center(
                                child: Text(
                                  scoreDisplay,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: scoreColor),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tag,
                                      style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 2),
                                  Text(reason,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B)),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: confidence == 'high'
                                    ? const Color(0xFFDCFCE7)
                                    : confidence == 'medium'
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                confidence == 'high'
                                    ? 'High'
                                    : confidence == 'medium'
                                        ? 'Med'
                                        : 'Low',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: confidence == 'high'
                                      ? const Color(0xFF16A34A)
                                      : confidence == 'medium'
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // Save button
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              decoration: const BoxDecoration(
                color: Colors.white,
                border:
                    Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedCount > 0
                        ? _indigo
                        : const Color(0xFF94A3B8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: selectedCount > 0
                      ? () => widget.onSave(
                            widget.estimates
                                .asMap()
                                .entries
                                .where((entry) => _selected[entry.key])
                                .map((entry) => entry.value)
                                .toList(),
                          )
                      : null,
                  child: Text(
                    'Save $selectedCount BCS Records',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
