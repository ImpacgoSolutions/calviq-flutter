import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:dfms/services/cow_scc_service.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';

class CowSccScreen extends StatefulWidget {
  const CowSccScreen({super.key});

  @override
  State<CowSccScreen> createState() => _CowSccScreenState();
}

class _CowSccScreenState extends State<CowSccScreen> {
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;
  String? _selectedCowTag;
  String? _selectedMonth;
  final TextEditingController _cowTagController = TextEditingController();

  static const _purple = Color(0xFF7C3AED);
  static const _purpleBg = Color(0xFFF5F3FF);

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
    _load();
  }

  @override
  void dispose() {
    _cowTagController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await CowSccService.getSccRecords(
        cowTag: _selectedCowTag,
        month: _selectedMonth,
      );
      if (!mounted) return;
      setState(() => _records = data);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Summary computations ─────────────────────────────────────────────────────
  int get _averageScc {
    if (_records.isEmpty) return 0;
    int sum = 0;
    for (final r in _records) {
      sum += _parseScc(r['scc_value']);
    }
    return sum ~/ _records.length;
  }

  int get _highRiskCowCount {
    final tags = <String>{};
    for (final r in _records) {
      if (_parseScc(r['scc_value']) >= 400000) {
        final tag = r['cow_tag']?.toString() ?? '';
        if (tag.isNotEmpty) tags.add(tag);
      }
    }
    return tags.length;
  }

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
      backgroundColor: const Color(0xFFF8FAFC),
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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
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
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          _summaryCard(
            value: '${_records.length}',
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
            bg: const Color(0xFFFEE2E2),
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
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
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
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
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
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedMonth,
                      isExpanded: true,
                      hint: const Text(
                        'All months',
                        style: TextStyle(
                            fontSize: 13, color: Color(0xFF94A3B8)),
                      ),
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF1E293B)),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All months',
                              style: TextStyle(fontSize: 13)),
                        ),
                        ..._monthOptions.map((m) => DropdownMenuItem<String>(
                              value: m,
                              child: Text(
                                DateFormat('MMM yyyy')
                                    .format(DateTime.parse('$m-01')),
                                style: const TextStyle(fontSize: 13),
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
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _purple));
    }
    if (_records.isEmpty) return _emptyState();

    return RefreshIndicator(
      color: _purple,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: _records.length,
        itemBuilder: (_, i) => _recordCard(_records[i]),
      ),
    );
  }

  // ── Record card ──────────────────────────────────────────────────────────────
  Widget _recordCard(Map<String, dynamic> record) {
    final tag = record['cow_tag']?.toString() ?? '—';
    final id = record['id']?.toString() ?? '';
    final scc = _parseScc(record['scc_value']);
    final category = CowSccService.sccCategory(scc);
    final color = CowSccService.sccColor(scc);
    final dateStr = _fmtDate(record['date'] ?? record['recorded_at']);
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
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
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
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      notes,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF94A3B8)),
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
                color: _purpleBg,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.water_drop_outlined,
                  size: 40, color: _purple),
            ),
            const SizedBox(height: 20),
            const Text(
              'No SCC records found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap + to add the first SCC reading.',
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

  // ── Add dialog ───────────────────────────────────────────────────────────────
  void _showAddDialog() {
    String cowTag = '';
    final sccCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
        text: DateFormat('dd MMM yyyy').format(DateTime.now()));
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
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
                  onSelected: (tag) => setSt(() => cowTag = tag),
                ),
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
                  'date': DateFormat('yyyy-MM-dd').format(selectedDate),
                  'scc_value': sccValue,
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
        ),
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
