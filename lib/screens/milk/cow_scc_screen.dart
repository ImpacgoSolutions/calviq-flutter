import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:calviq/services/cow_scc_service.dart';
import 'package:calviq/services/paginated_list_controller.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/widgets/empty_state.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';

class CowSccScreen extends StatefulWidget {
  const CowSccScreen({super.key});

  @override
  State<CowSccScreen> createState() => _CowSccScreenState();
}

class _CowSccScreenState extends State<CowSccScreen> {
  // Server-side pagination: records are loaded 50 at a time as the user
  // scrolls; the cow tag / month filters are applied by the server and the
  // summary tiles come from the server's `summary` over the same filters.
  final _list = PaginatedListController(endpoint: '/cow-scc', includeTotal: true);
  Map<String, dynamic>? _summary;
  int _total = 0;
  String? _selectedCowTag;
  String? _selectedMonth;
  final TextEditingController _cowTagController = TextEditingController();

  static const _purple = Color(0xFF7C3AED);
  Color get _purpleBg => context.purpleBgColor;

  // ── Month options ────────────────────────────────────────────────────────────
  List<String> get _monthOptions {
    final now = DateTime.now();
    return List.generate(6, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return DateFormat('yyyy-MM').format(d);
    });
  }

  // ── Lifecycle ────────────────────────────────────────────────────────────────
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
    _cowTagController.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (!mounted) return;
    setState(() {
      // Keep the last tile values while a reload is in flight.
      if (!_list.isLoading) {
        _summary = _list.summary;
        _total = _list.total;
      }
    });
  }

  /// Same filters CowSccService.getSccRecords sent (exact cow_tag + month).
  Map<String, String?> _serverFilters() => {
        'cow_tag': _selectedCowTag,
        'month': _selectedMonth,
      };

  /// Reloads page 1 with the current filters (and the summary). Used on open,
  /// filter changes, pull-to-refresh and after add / delete.
  Future<void> _load() {
    final f = _serverFilters();
    final clean = <String, String>{
      for (final e in f.entries)
        if (e.value != null && e.value!.trim().isNotEmpty) e.key: e.value!.trim(),
    };
    return mapEquals(clean, _list.filters) && _list.hasStarted
        ? _list.refresh()
        : _list.setFilters(f);
  }

  List<Map<String, dynamic>> get _records => _list.items;

  // ── Summary values (server-computed over the filtered rows) ──────────────────
  int get _averageScc => (_summary?['avg_scc'] as num?)?.toInt() ?? 0;

  int get _highRiskCowCount => (_summary?['high_risk_cows'] as num?)?.toInt() ?? 0;

  int _parseScc(dynamic raw) {
    if (raw == null) return 0;
    return int.tryParse(raw.toString()) ?? 0;
  }

  // ── Number formatter ─────────────────────────────────────────────────────────
  String _fmtScc(int value) {
    return NumberFormat('#,###').format(value);
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: _purple,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Individual Cow SCC History',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        backgroundColor: _purple,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: Column(
        children: [
          _summaryStrip(),
          _filterRow(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  // ── Summary strip ────────────────────────────────────────────────────────────
  Widget _summaryStrip() {
    final avg = _averageScc;
    final avgColor = avg == 0 ? _purple : CowSccService.sccColor(avg);

    return Container(
      color: context.cardColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          _summaryCard(
            value: '$_total',
            label: 'Total Records',
            color: _purple,
            bg: _purpleBg,
          ),
          const SizedBox(width: 8),
          _summaryCard(
            value: avg == 0 ? '—' : _fmtScc(avg),
            label: 'Average SCC',
            color: avgColor,
            bg: avgColor.withValues(alpha: 0.1),
            small: true,
          ),
          const SizedBox(width: 8),
          _summaryCard(
            value: '$_highRiskCowCount',
            label: 'High Risk Cows',
            color: const Color(0xFFEF4444),
            bg: context.errorBgColor,
          ),
        ],
      ),
    );
  }

  Widget _summaryCard({
    required String value,
    required String label,
    required Color color,
    required Color bg,
    bool small = false,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: small ? 14 : 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ── Filter row ───────────────────────────────────────────────────────────────
  Widget _filterRow() {
    return Container(
      color: context.cardColor,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Divider(height: 1, color: context.borderColor),
          const SizedBox(height: 10),
          Row(
            children: [
              // Cow tag text field
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _cowTagController,
                  decoration: InputDecoration(
                    hintText: 'Cow tag…',
                    hintStyle: const TextStyle(
                        fontSize: 13, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search,
                        size: 18, color: Color(0xFF94A3B8)),
                    suffixIcon: _cowTagController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear,
                                size: 16, color: Color(0xFF94A3B8)),
                            onPressed: () {
                              _cowTagController.clear();
                              setState(() => _selectedCowTag = null);
                              _load();
                            },
                          )
                        : IconButton(
                            icon: const Icon(Icons.qr_code_scanner, size: 20),
                            onPressed: () async {
                              final result = await Navigator.of(context).push<Map<String, dynamic>>(
                                MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                              if (result != null) {
                                final tag = result['tag_number']?.toString() ?? '';
                                setState(() {
                                  _cowTagController.text = tag;
                                  _selectedCowTag = tag;
                                });
                                _load();
                              }
                            },
                          ),
                    filled: true,
                    fillColor: context.inputFillColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 9),
                  ),
                  onChanged: (v) {
                    setState(() =>
                        _selectedCowTag = v.trim().isEmpty ? null : v.trim());
                  },
                  onSubmitted: (_) => _load(),
                  textInputAction: TextInputAction.search,
                ),
              ),
              const SizedBox(width: 8),
              // Month dropdown
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: context.inputFillColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedMonth,
                      isExpanded: true,
                      hint: Text(
                        'All months',
                        style: TextStyle(
                            fontSize: 13, color: context.textSecondary),
                      ),
                      style: TextStyle(
                          fontSize: 13, color: context.textPrimary),
                      items: [
                        DropdownMenuItem<String>(
                          value: null,
                          child: Text('All months',
                              style: TextStyle(fontSize: 13, color: context.textPrimary)),
                        ),
                        ..._monthOptions.map((m) => DropdownMenuItem<String>(
                              value: m,
                              child: Text(
                                DateFormat('MMM yyyy')
                                    .format(DateTime.parse('$m-01')),
                                style: TextStyle(fontSize: 13, color: context.textPrimary),
                              ),
                            )),
                      ],
                      onChanged: (v) {
                        setState(() => _selectedMonth = v);
                        _load();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Clear filters button
              TextButton(
                onPressed: () {
                  _cowTagController.clear();
                  setState(() {
                    _selectedCowTag = null;
                    _selectedMonth = null;
                  });
                  _load();
                },
                style: TextButton.styleFrom(
                  foregroundColor: _purple,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Clear',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────────
  Widget _body() {
    final records = _records;
    if (!_list.hasStarted || (_list.isLoading && records.isEmpty)) {
      return const Center(child: CircularProgressIndicator(color: _purple));
    }
    if (records.isEmpty) return _list.hasError ? _errorState() : _emptyState();

    return RefreshIndicator(
      color: _purple,
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: _list.onScroll,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: records.length + (_list.hasNext || _list.hasError ? 1 : 0),
          itemBuilder: (_, i) => i < records.length
              ? _recordCard(records[i])
              : _listFooter(),
        ),
      ),
    );
  }

  // ── Pagination footer / error ────────────────────────────────────────────────
  /// Spinner while the next page loads; a retry link if it failed.
  Widget _listFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: _purple),
            label: const Text('Failed to load. Retry', style: TextStyle(color: _purple)),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _purple)),
      ),
    );
  }

  Widget _errorState() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('Failed to load SCC records', style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  // ── Record card ──────────────────────────────────────────────────────────────
  Widget _recordCard(Map<String, dynamic> record) {
    final tag = record['cow_tag']?.toString() ?? '—';
    final id = record['id']?.toString() ?? '';
    final scc = _parseScc(record['scc_value']);
    final category = CowSccService.sccCategory(scc);
    final color = CowSccService.sccColor(scc);
    final dateStr = _fmtDate(record['test_date'] ?? record['recorded_at']);
    final recordedBy = record['recorded_by']?.toString();
    final notes = record['notes']?.toString();

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SCC circle
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.water_drop_outlined,
                  color: color,
                  size: 26,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          tag,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimary,
                          ),
                        ),
                      ),
                      // Category badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Delete button
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Color(0xFFDC2626), size: 18),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => _confirmDelete(id, tag),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_fmtScc(scc)} cells/mL',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (dateStr.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondary),
                    ),
                  ],
                  if (recordedBy != null && recordedBy.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'By: $recordedBy',
                      style: TextStyle(fontSize: 11, color: context.textSecondary),
                    ),
                  ],
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      notes,
                      style: TextStyle(
                          fontSize: 12, color: context.textSecondary),
                      maxLines: 2,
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

  // ── Empty state ──────────────────────────────────────────────────────────────
  Widget _emptyState() {
    return const EmptyStateWidget(
      icon: Icons.biotech_outlined,
      title: 'No SCC Records',
      subtitle: 'Individual cow somatic cell count records will be listed here.',
    );
  }

  // ── Add dialog ───────────────────────────────────────────────────────────────
  void _showAddDialog() {
    String cowTag = '';
    String recordedBy = '';
    final sccCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
        text: DateFormat('dd MMM yyyy').format(DateTime.now()));
    DateTime selectedDate = DateTime.now();
    bool estimateBusy = false;
    String? estimateNote;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          Future<void> runEstimate() async {
            if (cowTag.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Select a cow tag first')),
              );
              return;
            }
            setSt(() { estimateBusy = true; estimateNote = null; });
            try {
              final data = await CowSccService.estimateScc(cowTag);
              if (data['estimated_scc'] != null) {
                final scc = (data['estimated_scc'] as num).toInt();
                final confidence = data['confidence']?.toString() ?? 'medium';
                final reason = data['reason']?.toString() ?? '';
                final mastitis = data['active_mastitis'];
                final drop = data['yield_drop_pct'];
                setSt(() {
                  sccCtrl.text = scc.toString();
                  estimateBusy = false;
                  final icon = confidence == 'high' ? '🟢' : confidence == 'medium' ? '🟡' : '🔴';
                  estimateNote = '$icon Estimated ${_fmtScc(scc)} — $reason'
                      '${mastitis != null ? ' ⚠️ Mastitis detected' : ''}'
                      '${drop != null && drop > 0 ? ' · ${drop}% milk drop' : ''}';
                });
              } else {
                setSt(() { estimateBusy = false; estimateNote = '⚠️ Not enough data to estimate'; });
              }
            } catch (_) {
              setSt(() { estimateBusy = false; estimateNote = '⚠️ Estimate failed — check connection'; });
            }
          }

          return AlertDialog(
          title: const Text(
            'Add SCC Record',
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
                  onSelected: (tag) => setSt(() { cowTag = tag; estimateNote = null; }),
                  onQrScan: () async {
                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                    if (result != null) {
                      final tag = result['tag_number']?.toString() ?? '';
                      setSt(() { cowTag = tag; });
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
                            : [const Color(0xFF7C3AED), const Color(0xFF9F67FA)],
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
                            Icon(Icons.biotech_outlined, color: Colors.white, size: 18),
                            SizedBox(width: 8),
                            Text('Auto Estimate SCC', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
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
                      color: const Color(0xFFF5F3FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFC4B5FD)),
                    ),
                    child: Text(estimateNote!, style: const TextStyle(fontSize: 11, color: Color(0xFF4C1D95))),
                  ),
                ],
                const SizedBox(height: 12),
                // Date picker
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      builder: (c, child) => Theme(
                        data: Theme.of(c).copyWith(
                          colorScheme: const ColorScheme.light(
                              primary: _purple),
                        ),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      setSt(() {
                        selectedDate = picked;
                        dateCtrl.text =
                            DateFormat('dd MMM yyyy').format(picked);
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: _dialogField(
                      dateCtrl,
                      'Date*',
                      suffix: const Icon(Icons.calendar_today_outlined,
                          size: 18, color: Color(0xFF64748B)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // SCC value
                TextField(
                  controller: sccCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    labelText: 'SCC (cells/mL)*',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 12),
                StaffDropdown(
                  label: 'Recorded By',
                  onChanged: (name) => recordedBy = name,
                  includeNoneOption: true,
                ),
                const SizedBox(height: 12),
                // Notes
                _dialogField(notesCtrl, 'Notes (optional)', maxLines: 3),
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
                backgroundColor: _purple,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final sccText = sccCtrl.text.trim();

                if (cowTag.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Cow tag is required')),
                  );
                  return;
                }
                if (sccText.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                        content: Text('SCC value is required')),
                  );
                  return;
                }
                final sccValue = int.tryParse(sccText);
                if (sccValue == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                        content: Text('SCC value must be a whole number')),
                  );
                  return;
                }

                Navigator.pop(ctx);
                final result = await CowSccService.addSccRecord({
                  'cow_tag': cowTag,
                  'test_date': DateFormat('yyyy-MM-dd').format(selectedDate),
                  'scc_value': sccValue,
                  if (recordedBy.trim().isNotEmpty) 'recorded_by': recordedBy.trim(),
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                });
                if (!mounted) return;
                _load();
                if (result['scc_alert'] == true) {
                  showDialog(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('High SCC Detected',
                          style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700)),
                      content: Text(
                          'SCC for cow $cowTag is ≥ 400,000 cells/mL — consider creating a mastitis case.',
                          style: const TextStyle(fontSize: 14)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(c),
                          child: const Text('Dismiss'),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white),
                          onPressed: () {
                            Navigator.pop(c);
                            context.go('/health/mastitis');
                          },
                          child: const Text('Go to Mastitis'),
                        ),
                      ],
                    ),
                  );
                }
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
  Future<void> _confirmDelete(String id, String tag) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete SCC Record'),
            content: Text(
                'Delete the SCC record for $tag? This cannot be undone.'),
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
      await CowSccService.deleteSccRecord(id);
      if (!mounted) return;
      _load();
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────
  Widget _dialogField(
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
}
