import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/feed_nutrition_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../widgets/empty_state.dart';
import 'package:calviq/utils/app_theme.dart';

class ForageSupplementScreen extends StatefulWidget {
  const ForageSupplementScreen({super.key});

  @override
  State<ForageSupplementScreen> createState() => _ForageSupplementScreenState();
}

class _ForageSupplementScreenState extends State<ForageSupplementScreen> {
  // Server-side pagination: logs are loaded 50 at a time as the user scrolls;
  // the 30-day window and the type chip are applied by the server, and the
  // entry count is the server's exact pagination.total_records.
  final _list = PaginatedListController(
      endpoint: '/supplement-logs', includeTotal: true, filters: const {'days': '30'});
  String? _typeFilter;

  static const _types = ['forage', 'supplement', 'mineral', 'additive'];

  static const _typeColors = {
    'forage': Color(0xFF166534),
    'supplement': Color(0xFF0891B2),
    'mineral': Color(0xFFD97706),
    'additive': Color(0xFF7C3AED),
  };

  Map<String, Color> get _typeBg => {
    'forage': context.successBorderColor,
    'supplement': const Color(0xFFCFFAFE),
    'mineral': context.warningBgColor,
    'additive': context.purpleBgColor,
  };

  // Human-readable descriptions per type
  static const _typeDesc = {
    'forage': 'Grasses, silage, hay, straw, maize — bulk dry feed',
    'supplement': 'Concentrates, grain, protein meals, pellets',
    'mineral': 'Salt licks, limestone, magnesium, phosphorus',
    'additive': 'Buffers, yeasts, enzymes, rumen modifiers',
  };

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
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 (keeping the current type filter).
  /// Used on open, pull-to-refresh and after add / delete.
  Future<void> _load() => _list.refresh();

  /// Applies the type chip on the server (resets to page 1).
  void _applyFilters() => _list.setFilters({'days': '30', 'type': _typeFilter});

  List<Map<String, dynamic>> get _logs => _list.items;
  bool get _loading => !_list.hasStarted || (_list.isLoading && _logs.isEmpty);

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Forages & Supplement Log',
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFF166534),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text('Log Entry', style: TextStyle(fontSize: _rfs(13), color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: Column(
        children: [
          // Info banner
          _infoBanner(hp),

          // Type filter chips
          Container(
            color: context.surfaceColor,
            padding: EdgeInsets.symmetric(horizontal: hp, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _filterChip(null, 'All', 'Show everything'),
                const SizedBox(width: 8),
                ..._types.map((t) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _filterChip(
                        t,
                        t[0].toUpperCase() + t.substring(1),
                        _typeDesc[t] ?? '',
                      ),
                    )),
              ]),
            ),
          ),

          // Count strip
          if (!_loading && _logs.isNotEmpty)
            Container(
              color: context.bgColor,
              padding: EdgeInsets.symmetric(horizontal: hp, vertical: 6),
              child: Row(children: [
                Text('${_list.total} entries in the last 30 days',
                    style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
                const Spacer(),
                if (_typeFilter != null)
                  GestureDetector(
                    onTap: () { setState(() => _typeFilter = null); _applyFilters(); },
                    child: Text('Clear filter',
                        style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF166534),
                            fontWeight: FontWeight.w600)),
                  ),
              ]),
            ),

          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
                : _logs.isEmpty
                    ? (_list.hasError ? _buildError() : _emptyState(hp))
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: const Color(0xFF166634),
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                            padding: EdgeInsets.fromLTRB(hp, 8, hp, 100),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _logs.length + (_list.hasNext || _list.hasError ? 1 : 0),
                            itemBuilder: (_, i) => i < _logs.length
                                ? _logCard(_logs[i])
                                : _buildListFooter(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  // ── Pagination footer / error ────────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF166534)),
            label: const Text('Failed to load — Retry', style: TextStyle(color: Color(0xFF166534))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166634))),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('Failed to load entries', style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  // ── Info banner ──────────────────────────────────────────────────────────────

  Widget _infoBanner(double hp) {
    return Container(
      color: context.amberBgColor,
      padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 16),
          const SizedBox(width: 8),
          Text('What does this log track?',
              style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w700, color: const Color(0xFF92400E))),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: _types.map((t) {
          final color = _typeColors[t] ?? const Color(0xFF166534);
          final bg = _typeBg[t] ?? context.successBorderColor;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t[0].toUpperCase() + t.substring(1),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
              Text(_typeDesc[t] ?? '',
                  style: TextStyle(fontSize: 10, color: color.withValues(alpha: 0.8))),
            ]),
          );
        }).toList()),
      ]),
    );
  }

  // ── Filter chips ─────────────────────────────────────────────────────────────

  Widget _filterChip(String? type, String label, String tooltip) {
    final selected = _typeFilter == type;
    final color = type != null ? (_typeColors[type] ?? const Color(0xFF166634)) : const Color(0xFF166634);
    final bg = type != null ? (_typeBg[type] ?? context.successBorderColor) : context.successBorderColor;
    return Tooltip(
      message: tooltip,
      child: ChoiceChip(
        label: Text(label,
            style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w600,
                color: selected ? Colors.white : color)),
        selected: selected,
        selectedColor: color,
        backgroundColor: bg,
        side: BorderSide(color: selected ? color : color.withValues(alpha: 0.3)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (_) {
          setState(() => _typeFilter = type);
          _applyFilters(); // resets to page 1 on the server
        },
      ),
    );
  }

  // ── Empty state ──────────────────────────────────────────────────────────────

  Widget _emptyState(double hp) {
    final isFiltered = _typeFilter != null;
    if (!isFiltered) {
      return const EmptyStateWidget(
        icon: Icons.eco_outlined,
        title: 'No Forage Records',
        subtitle: 'Forage and supplement usage records for your herd will appear here.',
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              color: _typeBg[_typeFilter] ?? context.successBorderColor,
              borderRadius: BorderRadius.circular(36),
            ),
            child: Icon(
              _typeIcon(_typeFilter!),
              size: 36,
              color: _typeColors[_typeFilter] ?? const Color(0xFF166634),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No ${_typeFilter![0].toUpperCase()}${_typeFilter!.substring(1)} entries in 30 days',
            style: TextStyle(
                fontSize: _rfs(16), fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            'Try "All" filter to see other entries, or tap "Log Entry" to add a ${_typeFilter!} record.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(13), color: context.textSecondary, height: 1.5),
          ),
        ]),
      ),
    );
  }

  // ── Log card ─────────────────────────────────────────────────────────────────

  Widget _logCard(Map<String, dynamic> log) {
    final type = (log['supplement_type'] ?? 'supplement').toString().toLowerCase();
    final color = _typeColors[type] ?? const Color(0xFF166534);
    final bg = _typeBg[type] ?? context.successBorderColor;
    final qty = _n(log['quantity']);
    final unit = log['unit'] ?? 'kg';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.borderColor)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 42, height: 42,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(_typeIcon(type), color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(log['supplement_name'] ?? '',
                      style: TextStyle(
                          fontSize: _rfs(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
                ),
                Text(_fmtDate(log['log_date']),
                    style: TextStyle(fontSize: _rfs(11), color: context.textSecondary)),
              ]),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _typeTag(type, color, bg),
                _qtyTag('${qty.toStringAsFixed(1)} $unit', color),
                if (log['block_name'] != null && log['block_name'].toString().isNotEmpty)
                  _groupTag(log['block_name'].toString()),
              ]),
              if (log['notes'] != null && log['notes'].toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(log['notes'],
                      style: TextStyle(fontSize: _rfs(11), color: const Color(0xFF94A3B8)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
            onPressed: () => _deleteLog(log['id'].toString()),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      ),
    );
  }

  Widget _typeTag(String type, Color color, Color bg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(type[0].toUpperCase() + type.substring(1),
            style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)));

  Widget _qtyTag(String qty, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(6)),
        child: Text(qty, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)));

  Widget _groupTag(String group) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: context.iconBoxColor, borderRadius: BorderRadius.circular(6)),
        child: Text(group, style: TextStyle(fontSize: 11, color: context.textSecondary)));

  IconData _typeIcon(String type) {
    switch (type) {
      case 'forage': return Icons.grass;
      case 'mineral': return Icons.water_drop;
      case 'additive': return Icons.science;
      default: return Icons.medication;
    }
  }

  // ── Delete ───────────────────────────────────────────────────────────────────

  Future<void> _deleteLog(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Entry'),
            content: const Text('Remove this log entry? This cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
            ],
          ),
        ) ??
        false;
    if (ok) {
      await FeedNutritionService.deleteSupplementLog(id);
      _load();
    }
  }

  // ── Add dialog ───────────────────────────────────────────────────────────────

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final blockCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String type = 'supplement';
    String unit = 'kg';
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Log Supplement / Forage'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Type selector with description
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(
                  labelText: 'What type of feed is this?',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                items: _types.map((t) => DropdownMenuItem(
                  value: t,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t[0].toUpperCase() + t.substring(1),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(_typeDesc[t] ?? '',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                  ]),
                )).toList(),
                onChanged: (v) => setSt(() => type = v!),
              ),
              const SizedBox(height: 10),
              _tf(nameCtrl, 'Name of feed / supplement*',
                  hint: _nameHint(type)),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (p != null) {
                    setSt(() {
                      date = DateFormat('yyyy-MM-dd').format(p);
                      dateCtrl.text = DateFormat('dd/MM/yyyy').format(p);
                    });
                  }
                },
                child: IgnorePointer(child: _tf(dateCtrl, 'Date given to cows')),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  flex: 2,
                  child: _tf(qtyCtrl, 'Quantity given*',
                      hint: 'Total amount for all cows', num: true),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: unit,
                    decoration: const InputDecoration(
                      labelText: 'Unit',
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                    items: ['kg', 'g', 'L', 'mL', 'tonne']
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (v) => setSt(() => unit = v!),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              _tf(blockCtrl, 'Cow group / paddock (optional)',
                  hint: 'e.g. Lactating cows, North Paddock, All'),
              const SizedBox(height: 10),
              _tf(notesCtrl, 'Notes (optional)',
                  hint: 'e.g. Vet recommended, due to heat stress, etc.'),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white),
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || qtyCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await FeedNutritionService.addSupplementLog({
                  'supplement_name': nameCtrl.text.trim(),
                  'supplement_type': type,
                  'log_date': date,
                  'quantity': double.tryParse(qtyCtrl.text) ?? 0,
                  'unit': unit,
                  'block_name': blockCtrl.text.trim().isEmpty ? null : blockCtrl.text.trim(),
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                });
                _load();
              },
              child: const Text('Save Entry'),
            ),
          ],
        ),
      ),
    );
  }

  String _nameHint(String type) {
    switch (type) {
      case 'forage': return 'e.g. Maize Silage, Rhodes Grass, Wheat Straw';
      case 'supplement': return 'e.g. Soybean Meal, Bypass Protein, Concentrate Mix';
      case 'mineral': return 'e.g. Limestone, Magnesium Oxide, Salt Block';
      case 'additive': return 'e.g. Rumen Buffer, Yeast Culture, Monensin';
      default: return 'Enter the name of this feed';
    }
  }

  Widget _tf(TextEditingController c, String label, {bool num = false, String? hint}) {
    return TextField(
      controller: c,
      keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }
}
