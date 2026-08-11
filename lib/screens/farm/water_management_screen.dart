import 'package:flutter/material.dart';
import 'package:dfms/services/water_service.dart';
import 'package:intl/intl.dart';

class WaterManagementScreen extends StatefulWidget {
  const WaterManagementScreen({super.key});

  @override
  State<WaterManagementScreen> createState() => _WaterManagementScreenState();
}

class _WaterManagementScreenState extends State<WaterManagementScreen> {
  List<Map<String, dynamic>> _readings = [];
  bool _loading = true;
  String? _selectedSource;
  String? _selectedMonth;

  static const _primaryBlue = Color(0xFF0EA5E9);
  static const _bgColor = Color(0xFFF8FAFC);
  static const _cardBorder = Color(0xFFE2E8F0);
  static const _textDark = Color(0xFF1E293B);
  static const _textMid = Color(0xFF64748B);
  static const _textLight = Color(0xFF94A3B8);

  static const _sources = [
    'borehole',
    'municipal',
    'tank',
    'river',
    'other',
  ];

  static const _sourceLabels = {
    'borehole': 'Borehole',
    'municipal': 'Municipal',
    'tank': 'Tank',
    'river': 'River',
    'other': 'Other',
  };

  List<String> get _monthOptions {
    final now = DateTime.now();
    return List.generate(6, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return DateFormat('yyyy-MM').format(d);
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await WaterService.getReadings(
      source: _selectedSource,
      month: _selectedMonth,
    );
    if (!mounted) return;
    setState(() {
      _readings = data;
      _loading = false;
    });
  }

  // ── Summary helpers ──────────────────────────────────────────────────────────

  int get _totalReadings => _readings.length;

  String get _averageUsage {
    if (_readings.isEmpty) return '—';
    final values = _readings
        .map((r) => (r['usage_liters'] as num?)?.toDouble() ?? 0.0)
        .where((v) => v > 0)
        .toList();
    if (values.isEmpty) return '—';
    final avg = values.reduce((a, b) => a + b) / values.length;
    return '${_fmtLitres(avg)} L/day';
  }

  Map<String, dynamic>? get _latestReading {
    if (_readings.isEmpty) return null;
    final sorted = List<Map<String, dynamic>>.from(_readings);
    sorted.sort((a, b) {
      final da = a['reading_date']?.toString() ?? '';
      final db = b['reading_date']?.toString() ?? '';
      return db.compareTo(da);
    });
    return sorted.first;
  }

  // ── Formatters ───────────────────────────────────────────────────────────────

  String _fmtLitres(num? v) {
    if (v == null) return '0';
    final n = NumberFormat('#,###');
    return n.format(v.toInt());
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }

  String _fmtMonthLabel(String ym) {
    try {
      return DateFormat('MMM yyyy').format(DateFormat('yyyy-MM').parse(ym));
    } catch (_) {
      return ym;
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: AppBar(
        backgroundColor: _primaryBlue,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Water Management',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: _primaryBlue,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Add Reading',
          style:
              TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(children: [
        _summaryStrip(),
        _filterRow(),
        Expanded(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: _primaryBlue))
              : _readings.isEmpty
                  ? _emptyState()
                  : RefreshIndicator(
                      color: _primaryBlue,
                      onRefresh: _load,
                      child: ListView.builder(
                        padding:
                            const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: _readings.length,
                        itemBuilder: (_, i) => _card(_readings[i]),
                      ),
                    ),
        ),
      ]),
    );
  }

  // ── Summary strip ─────────────────────────────────────────────────────────────

  Widget _summaryStrip() {
    final latest = _latestReading;
    final latestQuality = latest?['quality']?.toString() ?? 'untested';

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(children: [
        _summaryCard(
          icon: Icons.water_drop_outlined,
          label: 'Total Readings',
          value: '$_totalReadings',
          color: _primaryBlue,
        ),
        const SizedBox(width: 10),
        _summaryCard(
          icon: Icons.analytics_outlined,
          label: 'Avg Usage',
          value: _averageUsage,
          color: const Color(0xFF8B5CF6),
        ),
        const SizedBox(width: 10),
        _summaryQualityCard(latestQuality),
      ]),
    );
  }

  Widget _summaryCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.1),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(fontSize: 10, color: _textMid),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  Widget _summaryQualityCard(String quality) {
    final color = WaterService.qualityColor(quality);
    final label = WaterService.qualityLabel(quality);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.science_outlined, color: color, size: 18),
          const SizedBox(height: 6),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color),
            ),
          ),
          const SizedBox(height: 2),
          const Text('Latest Quality',
              style: TextStyle(fontSize: 10, color: _textMid),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }

  // ── Filter row ────────────────────────────────────────────────────────────────

  Widget _filterRow() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(children: [
        Expanded(
          child: _filterDropdown<String?>(
            value: _selectedSource,
            hint: 'All Sources',
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Sources'),
              ),
              ..._sources.map((s) => DropdownMenuItem<String?>(
                    value: s,
                    child: Text(_sourceLabels[s] ?? s),
                  )),
            ],
            onChanged: (v) {
              setState(() => _selectedSource = v);
              _load();
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _filterDropdown<String?>(
            value: _selectedMonth,
            hint: 'All Months',
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All Months'),
              ),
              ..._monthOptions.map((m) => DropdownMenuItem<String?>(
                    value: m,
                    child: Text(_fmtMonthLabel(m)),
                  )),
            ],
            onChanged: (v) {
              setState(() => _selectedMonth = v);
              _load();
            },
          ),
        ),
      ]),
    );
  }

  Widget _filterDropdown<T>({
    required T value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _cardBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          hint: Text(hint,
              style: const TextStyle(fontSize: 13, color: _textMid)),
          isExpanded: true,
          isDense: true,
          icon: const Icon(Icons.keyboard_arrow_down,
              size: 18, color: _textMid),
          items: items,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 13, color: _textDark),
        ),
      ),
    );
  }

  // ── Reading card ──────────────────────────────────────────────────────────────

  Widget _card(Map<String, dynamic> r) {
    final source = r['source']?.toString() ?? 'unknown';
    final sourceLabel =
        _sourceLabels[source] ?? (source[0].toUpperCase() + source.substring(1));
    final usage = r['usage_liters'] as num?;
    final quality = r['quality']?.toString() ?? 'untested';
    final qualityColor = WaterService.qualityColor(quality);
    final qualityLabel = WaterService.qualityLabel(quality);
    final ph = r['ph_value'];
    final notes = r['notes']?.toString();
    final date = _fmtDate(r['reading_date']);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _primaryBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.water_drop,
                color: _primaryBlue, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        sourceLabel,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _textDark),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color:
                            qualityColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        qualityLabel,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: qualityColor),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 5),
                  Row(children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 13, color: _textMid),
                    const SizedBox(width: 4),
                    Text(date,
                        style: const TextStyle(
                            fontSize: 12, color: _textMid)),
                    const SizedBox(width: 12),
                    const Icon(Icons.water_outlined,
                        size: 13, color: _textMid),
                    const SizedBox(width: 4),
                    Text(
                      usage != null
                          ? '${_fmtLitres(usage)} L'
                          : '— L',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _textDark),
                    ),
                  ]),
                  if (ph != null) ...[
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.science_outlined,
                          size: 13, color: _textMid),
                      const SizedBox(width: 4),
                      Text('pH $ph',
                          style: const TextStyle(
                              fontSize: 12, color: _textMid)),
                    ]),
                  ],
                  if (notes != null && notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      notes,
                      style: const TextStyle(
                          fontSize: 12,
                          color: _textLight,
                          fontStyle: FontStyle.italic),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ]),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                color: Color(0xFFDC2626), size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () =>
                _deleteConfirm(r['id']?.toString() ?? ''),
          ),
        ]),
      ),
    );
  }

  // ── Add dialog ────────────────────────────────────────────────────────────────

  void _showAddDialog() {
    String source = _sources.first;
    DateTime selectedDate = DateTime.now();
    final dateCtrl = TextEditingController(
        text: DateFormat('dd/MM/yyyy').format(selectedDate));
    final usageCtrl = TextEditingController();
    String quality = 'untested';
    final phCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? usageError;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Add Water Reading',
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700)),
          contentPadding:
              const EdgeInsets.fromLTRB(20, 16, 20, 0),
          content: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Source
                  DropdownButtonFormField<String>(
                    value: source,
                    decoration: const InputDecoration(
                      labelText: 'Source *',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                    ),
                    items: _sources
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(
                                  _sourceLabels[s] ?? s),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setSt(() => source = v ?? source),
                  ),
                  const SizedBox(height: 12),
                  // Date picker
                  InkWell(
                    onTap: () async {
                      final p = await showDatePicker(
                        context: ctx,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now()
                            .add(const Duration(days: 1)),
                      );
                      if (p != null) {
                        setSt(() {
                          selectedDate = p;
                          dateCtrl.text =
                              DateFormat('dd/MM/yyyy').format(p);
                        });
                      }
                    },
                    child: IgnorePointer(
                      child: TextField(
                        controller: dateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          suffixIcon: Icon(
                              Icons.calendar_today_outlined,
                              size: 18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Usage
                  TextField(
                    controller: usageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Usage (litres) *',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                      errorText: usageError,
                    ),
                    onChanged: (_) {
                      if (usageError != null) {
                        setSt(() => usageError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  // Quality
                  DropdownButtonFormField<String>(
                    value: quality,
                    decoration: const InputDecoration(
                      labelText: 'Quality',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                    ),
                    items: ['good', 'acceptable', 'poor', 'untested']
                        .map((q) => DropdownMenuItem(
                              value: q,
                              child: Text(
                                  WaterService.qualityLabel(q)),
                            ))
                        .toList(),
                    onChanged: (v) =>
                        setSt(() => quality = v ?? quality),
                  ),
                  const SizedBox(height: 12),
                  // pH
                  TextField(
                    controller: phCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                            decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'pH Value (optional, 0.0–14.0)',
                      hintText: '7.0',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Notes
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryBlue,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final usageText = usageCtrl.text.trim();
                final usageParsed = int.tryParse(usageText);
                if (usageText.isEmpty || usageParsed == null) {
                  setSt(() =>
                      usageError = 'Enter a valid whole number');
                  return;
                }

                final phText = phCtrl.text.trim();
                double? phValue;
                if (phText.isNotEmpty) {
                  phValue = double.tryParse(phText);
                  if (phValue == null ||
                      phValue < 0 ||
                      phValue > 14) {
                    setSt(() {});
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'pH must be between 0.0 and 14.0')),
                    );
                    return;
                  }
                }

                Navigator.pop(ctx);

                final body = <String, dynamic>{
                  'source': source,
                  'reading_date': DateFormat('yyyy-MM-dd')
                      .format(selectedDate),
                  'usage_liters': usageParsed,
                  'quality': quality,
                  if (phValue != null) 'ph_value': phValue,
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                };

                await WaterService.addReading(body);
                if (!mounted) return;
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Delete confirm ────────────────────────────────────────────────────────────

  Future<void> _deleteConfirm(String id) async {
    if (id.isEmpty) return;
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Reading'),
            content: const Text(
                'Remove this water reading? This cannot be undone.'),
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
    if (!ok) return;
    await WaterService.deleteReading(id);
    if (!mounted) return;
    _load();
  }

  // ── Empty state ───────────────────────────────────────────────────────────────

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
                  color: _primaryBlue.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(40),
                ),
                child: const Icon(Icons.water_drop_outlined,
                    size: 40, color: _primaryBlue),
              ),
              const SizedBox(height: 20),
              const Text(
                'No Water Readings',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _textDark),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the + button to log a water usage reading.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 13, color: _textMid, height: 1.5),
              ),
            ]),
      ),
    );
  }
}
