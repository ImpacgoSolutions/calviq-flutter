import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import '../../widgets/animal_picker_scanner.dart';
import '../../services/mastitis_service.dart';
import '../../services/ocr_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';
import 'package:dio/dio.dart';

class MastitisScreen extends StatefulWidget {
  const MastitisScreen({super.key});

  @override
  State<MastitisScreen> createState() => _MastitisScreenState();
}

class _MastitisScreenState extends State<MastitisScreen>
    with SingleTickerProviderStateMixin {
  // Server-side pagination: one paged list per tab (status=active|resolved),
  // loaded 50 at a time as the user scrolls. The cow-tag search is applied by
  // the server before paging, and the tab counts are the server's exact
  // pagination.total_records for each tab (same filters).
  final _activeList = PaginatedListController(
      endpoint: '/mastitis', includeTotal: true, filters: const {'status': 'active'});
  final _resolvedList = PaginatedListController(
      endpoint: '/mastitis', includeTotal: true, filters: const {'status': 'resolved'});
  Timer? _searchDebounce;
  late TabController _tabs;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() => setState(() {}));
    _activeList.addListener(_onListChanged);
    _resolvedList.addListener(_onListChanged);
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _activeList.removeListener(_onListChanged);
    _resolvedList.removeListener(_onListChanged);
    _activeList.dispose();
    _resolvedList.dispose();
    _tabs.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 of both tabs (keeping the current search).
  /// Used on open, pull-to-refresh and after report / resolve / delete.
  Future<void> _load() =>
      Future.wait([_activeList.refresh(), _resolvedList.refresh()]);

  /// Applies the cow-tag search on the server (resets both tabs to page 1).
  void _applyFilters() {
    _searchDebounce?.cancel();
    final search = _searchCtrl.text.trim();
    _activeList.setFilters({'status': 'active', 'cow_tag': search});
    _resolvedList.setFilters({'status': 'resolved', 'cow_tag': search});
  }

  void _onSearchChanged(String v) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _applyFilters);
  }

  // ─── Severity helpers ──────────────────────────────────────────────────────

  Color _severityBg(String? s) {
    switch (s) {
      case 'subclinical': return context.infoBgColor;
      case 'moderate': return const Color(0xFFFFEDD5);
      case 'severe': return context.errorBgColor;
      default: return context.warningBgColor;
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
    bool ocrBusy = false;
    bool estimateBusy = false;
    String? estimateNote;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Future<void> runOcr() async {
            setS(() => ocrBusy = true);
            try {
              final file = await OcrService.pickFile();
              if (file == null) { setS(() => ocrBusy = false); return; }
              final result = await OcrService.extract(file, type: 'mastitis');
              final f = result.fields;
              setS(() {
                ocrBusy = false;
                if (f['severity'] != null) {
                  const valid = ['subclinical', 'mild', 'moderate', 'severe'];
                  if (valid.contains(f['severity'])) severity = f['severity']!;
                }
                if (f['detection_method'] != null) {
                  const valid = ['visual', 'clinical_signs', 'CMT', 'SCC'];
                  if (valid.contains(f['detection_method'])) {
                    detectionMethod = f['detection_method']!;
                    if (detectionMethod == 'SCC' && severity == 'mild') severity = 'severe';
                    if (detectionMethod == 'CMT') treatmentStarted = true;
                  }
                }
                if (f['quarters_affected'] != null) {
                  final q = f['quarters_affected']!.split(',').map((s) => s.trim()).where((s) => ['LF','LR','RF','RR'].contains(s)).toList();
                  if (q.isNotEmpty) quarters = q;
                }
                if (f['detection_date'] != null) {
                  try {
                    final p = f['detection_date']!.split('/');
                    if (p.length == 3) {
                      final yr = p[2].length == 2 ? '20${p[2]}' : p[2];
                      detectionDate = DateTime(int.parse(yr), int.parse(p[1]), int.parse(p[0]));
                    }
                  } catch (_) {}
                }
                if (f['cow_tag'] != null && cowTag.isEmpty) cowTag = f['cow_tag']!;
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Scanned ${result.foundCount} field(s) from lab report'),
                      backgroundColor: const Color(0xFF16A34A)));
              }
            } on OcrException catch (e) {
              setS(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message), backgroundColor: const Color(0xFFDC2626)));
            } on DioException catch (e) {
              setS(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Network error: ${e.message ?? 'Unknown'}'), backgroundColor: const Color(0xFFDC2626)));
            }
          }

          Future<void> pickDate() async {
            final picked = await showDatePicker(
              context: ctx,
              initialDate: detectionDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (picked != null) setS(() => detectionDate = picked);
          }

          Future<void> runEstimate() async {
            if (cowTag.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Select a cow tag first')),
              );
              return;
            }
            setS(() { estimateBusy = true; estimateNote = null; });
            try {
              final data = await MastitisService.estimateMastitis(cowTag);
              if (data['severity'] != null) {
                final sev     = data['severity'] as String;
                final method  = data['detection_method'] as String;
                final started = data['treatment_started'] as bool? ?? false;
                final conf    = data['confidence'] as String? ?? 'medium';
                final reason  = data['reason'] as String? ?? '';
                final warns   = (data['warnings'] as List?)?.cast<String>() ?? [];
                final drop    = data['yield_drop_pct'];
                final scc     = data['last_scc'];
                setS(() {
                  severity         = sev;
                  detectionMethod  = method;
                  treatmentStarted = started;
                  estimateBusy     = false;
                  final icon = conf == 'high' ? '🔴' : conf == 'medium' ? '🟡' : '⚪';
                  final warnStr = warns.isNotEmpty ? '\n⚠️ ${warns.first}' : '';
                  estimateNote = '$icon $reason'
                      '${scc != null ? ' · SCC ${(scc / 1000).toStringAsFixed(0)}k' : ''}'
                      '${drop != null && drop > 0 ? ' · ${drop}% milk drop' : ''}'
                      '$warnStr';
                });
              } else {
                setS(() { estimateBusy = false; estimateNote = '⚠️ Not enough data to estimate'; });
              }
            } catch (_) {
              setS(() { estimateBusy = false; estimateNote = '⚠️ Estimate failed — check connection'; });
            }
          }

          void toggleQuarter(String q) {
            if (q == 'All') {
              setS(() => quarters = quarters.length == 4 ? [] : ['LF', 'LR', 'RF', 'RR']);
            } else {
              setS(() {
                if (quarters.contains(q)) quarters.remove(q);
                else quarters.add(q);
              });
            }
          }

          bool allSelected = quarters.length == 4;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              'Report Mastitis Case',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // OCR scan button
                    GestureDetector(
                      onTap: ocrBusy ? null : runOcr,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFFEF4444)]),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ocrBusy
                            ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                SizedBox(width: 8),
                                Text('Scanning...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                              ])
                            : const Row(children: [
                                Icon(Icons.biotech_outlined, color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('Scan CMT / SCC Lab Report', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text('Auto-fills: severity, method, quarters, date', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                ])),
                                Icon(Icons.chevron_right, color: Colors.white70, size: 16),
                              ]),
                      ),
                    ),
                    const SizedBox(height: 14),
                    CowTagAutocomplete(
                      onSelected: (tag) => setS(() { cowTag = tag; estimateNote = null; }),
                      onQrScan: () async {
                        final result = await Navigator.of(context).push<Map<String, dynamic>>(
                          MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                        if (result != null) {
                          final tag = result['tag_number']?.toString() ?? '';
                          setS(() { cowTag = tag; });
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
                                : [const Color(0xFFD97706), const Color(0xFFF59E0B)],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: estimateBusy
                            ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                SizedBox(width: 16, height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                SizedBox(width: 10),
                                Text('Analysing…', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                              ])
                            : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Icon(Icons.psychology_outlined, color: Colors.white, size: 18),
                                SizedBox(width: 8),
                                Text('Auto Assess Severity', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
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
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Text(estimateNote!, style: const TextStyle(fontSize: 11, color: Color(0xFF78350F))),
                      ),
                    ],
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
                            Icon(Icons.calendar_today, size: 16, color: context.textSecondary),
                            const SizedBox(width: 8),
                            Text(
                              'Detection Date *: ${DateFormat('dd MMM yyyy').format(detectionDate)}',
                              style: TextStyle(fontSize: 14, color: context.textPrimary),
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
                    Text(
                      'Quarters Affected',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary),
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
                            color: quarters.contains(q) ? const Color(0xFFDC2626) : context.textSecondary,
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
                            color: allSelected ? const Color(0xFFDC2626) : context.textSecondary,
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
                          if (detectionMethod == 'SCC') severity = 'severe';
                          else if (detectionMethod == 'CMT') treatmentStarted = true;
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Treatment Started', style: TextStyle(fontSize: 14, color: context.textPrimary)),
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
                child: Text('Cancel', style: TextStyle(color: context.textSecondary)),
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
            title: Text(
              'Mark as Resolved',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mark $cowTag mastitis case as resolved?',
                  style: TextStyle(fontSize: 14, color: context.textPrimary),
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
                        Icon(Icons.calendar_today, size: 16, color: context.textSecondary),
                        const SizedBox(width: 8),
                        Text(
                          'Resolved Date: ${DateFormat('dd MMM yyyy').format(resolvedDate)}',
                          style: TextStyle(fontSize: 14, color: context.textPrimary),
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
                child: Text('Cancel', style: TextStyle(color: context.textSecondary)),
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
        title: Text('Delete Record?',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        content: Text('This action cannot be undone.',
            style: TextStyle(fontSize: 14, color: context.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: context.textSecondary)),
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
        SnackBar(content: const Text('Record deleted'), backgroundColor: context.textSecondary),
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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Mastitis Records',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary),
        ),
        actions: const [],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(96),
          child: Column(
            children: [
              _buildSearchBar(),
              TabBar(
                controller: _tabs,
                labelColor: const Color(0xFFDC2626),
                unselectedLabelColor: context.textSecondary,
                indicatorColor: const Color(0xFFDC2626),
                indicatorWeight: 2.5,
                labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                tabs: [
                  Tab(text: 'Active (${_activeList.total})'),
                  Tab(text: 'Resolved (${_resolvedList.total})'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: !_activeList.hasStarted || !_resolvedList.hasStarted
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : TabBarView(
              controller: _tabs,
              children: [
                _buildList(_activeList, isActive: true),
                _buildList(_resolvedList, isActive: false),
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
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'Search by cow tag...',
          hintStyle: TextStyle(color: context.textSecondary, fontSize: 14),
          prefixIcon: Icon(Icons.search, color: context.textSecondary, size: 20),
          suffixIcon: _searchCtrl.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, size: 18, color: context.textSecondary),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() {});
                    _applyFilters();
                  },
                )
              : null,
          filled: true,
          fillColor: context.neutralBgColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        onSubmitted: (_) => _applyFilters(),
        onChanged: _onSearchChanged,
      ),
    );
  }

  Widget _buildList(PaginatedListController list, {required bool isActive}) {
    final items = list.items;
    if (list.isLoading && items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)));
    }
    if (items.isEmpty) {
      return list.hasError ? _buildError(list) : _buildEmpty(isActive: isActive);
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFDC2626),
      child: NotificationListener<ScrollNotification>(
        onNotification: list.onScroll,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length + (list.hasNext || list.hasError ? 1 : 0),
          itemBuilder: (_, i) => i < items.length
              ? _buildCard(items[i], isActive: isActive)
              : _buildListFooter(list),
        ),
      ),
    );
  }

  // ─── Pagination footer / error ─────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter(PaginatedListController list) {
    if (list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFFDC2626)),
            label: const Text('Failed to load — Retry', style: TextStyle(color: Color(0xFFDC2626))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFFDC2626))),
      ),
    );
  }

  Widget _buildError(PaginatedListController list) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('Failed to load records', style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: list.retry, child: const Text('Retry')),
        ]),
      );

  Widget _buildCard(Map<String, dynamic> record, {required bool isActive}) {
    final severity = record['severity']?.toString();
    final cowTag = record['cow_tag']?.toString() ?? '-';
    final detectionDate = _fmt(record['detection_date']);
    final detectionMethod = record['detection_method']?.toString();
    // `treatment_started` is a TEXT column in the farm database: older records
    // hold the treatment description ("Intramammary tube × 3 days…"), newer
    // ones hold "true"/"false". Any description counts as treatment started.
    final treatmentRaw = record['treatment_started'];
    final treatmentText = treatmentRaw?.toString().trim() ?? '';
    final treatmentStarted = treatmentRaw == true ||
        (treatmentRaw is! bool &&
            treatmentText.isNotEmpty &&
            !const {'false', '0', 'no', 'null'}.contains(treatmentText.toLowerCase()));
    // The description itself (if it is one) — shown on the card.
    final treatmentDetail = treatmentStarted &&
            !const {'true', '1', 'yes'}.contains(treatmentText.toLowerCase())
        ? treatmentText
        : null;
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
        color: context.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.borderColor,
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
                          color: isActive ? context.textPrimary : context.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Detected: $detectionDate',
                        style: TextStyle(fontSize: 12, color: context.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: context.textSecondary,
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
                  color: context.textSecondary,
                  bg: context.neutralBgColor,
                  muted: !isActive,
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Quarters row
            Row(
              children: [
                Text(
                  'Quarters: ',
                  style: TextStyle(fontSize: 12, color: context.textSecondary),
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
                          : context.neutralBgColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: affected
                            ? (isActive
                                ? const Color(0xFFDC2626).withValues(alpha: 0.4)
                                : const Color(0xFFDC2626).withValues(alpha: 0.2))
                            : context.borderColor,
                      ),
                    ),
                    child: Text(
                      q,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: affected
                            ? (isActive ? const Color(0xFFDC2626) : const Color(0xFFDC2626).withValues(alpha: 0.6))
                            : context.textSecondary,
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
                        bg: context.successBorderColor,
                        muted: !isActive)
                    : _chip('No Treatment',
                        color: const Color(0xFFDC2626),
                        bg: context.errorBgColor,
                        muted: !isActive),
                if (treatmentDetail != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Tooltip(
                      message: treatmentDetail,
                      child: Text(
                        treatmentDetail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: context.textSecondary),
                      ),
                    ),
                  ),
                ],
                if (!isActive && resolvedDate != null) ...[
                  const SizedBox(width: 6),
                  _chip(
                    'Resolved: ${_fmt(resolvedDate)}',
                    color: const Color(0xFF16A34A),
                    bg: context.successBorderColor,
                    muted: false,
                  ),
                ],
              ],
            ),

            if (notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                notes,
                style: TextStyle(fontSize: 12, color: context.textSecondary),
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
    return const EmptyStateWidget(
      icon: Icons.biotech_outlined,
      title: 'No Mastitis Records',
      subtitle: 'Mastitis detection and treatment records for your herd will appear here.',
    );
  }
}
