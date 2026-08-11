import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/milk_service.dart';

class BulkTankScreen extends StatefulWidget {
  const BulkTankScreen({super.key});
  @override
  State<BulkTankScreen> createState() => _BulkTankScreenState();
}

class _BulkTankScreenState extends State<BulkTankScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await MilkService.getBulkTankEntries(days: 30);
    if (mounted) setState(() { _entries = data; _loading = false; });
  }

  void _showAddDialog([Map<String, dynamic>? existing]) {
    final dateCtrl   = TextEditingController(text: existing?['entry_date']?.toString().substring(0,10) ?? DateFormat('yyyy-MM-dd').format(DateTime.now()));
    final volCtrl    = TextEditingController(text: existing?['volume_liters']?.toString() ?? '');
    final fatCtrl    = TextEditingController(text: existing?['fat_pct']?.toString() ?? '');
    final protCtrl   = TextEditingController(text: existing?['protein_pct']?.toString() ?? '');
    final sccCtrl    = TextEditingController(text: existing?['scc']?.toString() ?? '');
    final tempCtrl   = TextEditingController(text: existing?['temperature_c']?.toString() ?? '');
    final notesCtrl  = TextEditingController(text: existing?['notes']?.toString() ?? '');
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('Bulk Tank Entry', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 12),
              _field(dateCtrl, 'Date', 'yyyy-MM-dd', TextInputType.datetime),
              const SizedBox(height: 10),
              _field(volCtrl, 'Volume (Litres) *', 'e.g. 1200.5', const TextInputType.numberWithOptions(decimal: true)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(fatCtrl, 'Fat %', '3.8', const TextInputType.numberWithOptions(decimal: true))),
                const SizedBox(width: 10),
                Expanded(child: _field(protCtrl, 'Protein %', '3.2', const TextInputType.numberWithOptions(decimal: true))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(sccCtrl, 'SCC', '150000', TextInputType.number)),
                const SizedBox(width: 10),
                Expanded(child: _field(tempCtrl, 'Temp °C', '4.0', const TextInputType.numberWithOptions(decimal: true))),
              ]),
              const SizedBox(height: 10),
              _field(notesCtrl, 'Notes', 'Optional', TextInputType.text, maxLines: 2),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: saving ? null : () async {
                    if (volCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Volume is required'), backgroundColor: Color(0xFFDC2626)));
                      return;
                    }
                    setS(() => saving = true);
                    final ok = await MilkService.addBulkTankEntry({
                      'entry_date':   dateCtrl.text.trim(),
                      'volume_liters': double.tryParse(volCtrl.text) ?? 0,
                      if (fatCtrl.text.isNotEmpty) 'fat_pct': double.tryParse(fatCtrl.text),
                      if (protCtrl.text.isNotEmpty) 'protein_pct': double.tryParse(protCtrl.text),
                      if (sccCtrl.text.isNotEmpty) 'scc': int.tryParse(sccCtrl.text),
                      if (tempCtrl.text.isNotEmpty) 'temperature_c': double.tryParse(tempCtrl.text),
                      if (notesCtrl.text.isNotEmpty) 'notes': notesCtrl.text.trim(),
                    });
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (ok) _load();
                    else if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Failed to save entry'), backgroundColor: Color(0xFFDC2626)));
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0891B2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Entry', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String label, String hint, TextInputType kbType,
      {int maxLines = 1}) =>
    TextField(
      controller: ctrl,
      keyboardType: kbType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF0891B2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        labelStyle: const TextStyle(fontSize: 13),
        filled: true, fillColor: const Color(0xFFF9FAFB),
      ),
      style: const TextStyle(fontSize: 14),
    );

  Future<void> _delete(String id) async {
    final ok = await MilkService.deleteBulkTankEntry(id);
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF0891B2)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF0891B2),
              child: _entries.isEmpty
                ? _emptyState()
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _entryCard(_entries[i]),
                  ),
            )),
      ])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add Entry'),
        backgroundColor: const Color(0xFF0891B2),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _appBar() => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      const Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Bulk Tank', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        Text('Last 30 days', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      ]))),
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: _load, icon: const Icon(Icons.refresh, size: 20), padding: EdgeInsets.zero,
      )),
    ]),
  );

  Widget _entryCard(Map<String, dynamic> e) {
    final date   = e['entry_date']?.toString() ?? '';
    final label  = date.length >= 10
        ? DateFormat('EEE d MMM').format(DateTime.parse(date.substring(0,10)))
        : date;
    final vol    = double.tryParse(e['volume_liters']?.toString() ?? '0') ?? 0;
    final fat    = e['fat_pct'] != null ? '${e['fat_pct']}%' : '—';
    final prot   = e['protein_pct'] != null ? '${e['protein_pct']}%' : '—';
    final scc    = e['scc'] != null ? '${_fmt(e['scc'])} cells' : '—';
    final temp   = e['temperature_c'] != null ? '${e['temperature_c']}°C' : '—';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(6)),
              child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF0369A1))),
            ),
            const Spacer(),
            Flexible(child: Text('${vol.toStringAsFixed(0)} L',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0891B2)))),
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              onSelected: (v) { if (v == 'delete') _delete(e['id'].toString()); },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'delete', child: Row(children: [
                  Icon(Icons.delete_outline, size: 16, color: Color(0xFFDC2626)),
                  SizedBox(width: 8),
                  Text('Delete', style: TextStyle(color: Color(0xFFDC2626))),
                ])),
              ],
              child: const Icon(Icons.more_vert, size: 18, color: Color(0xFF9CA3AF)),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: [
            _chip('Fat', fat, const Color(0xFFF59E0B)),
            _chip('Protein', prot, const Color(0xFF7C3AED)),
            _chip('SCC', scc, const Color(0xFFDC2626)),
            _chip('Temp', temp, const Color(0xFF0891B2)),
          ]),
          if ((e['notes']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(e['notes'].toString(),
              style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ]),
      ),
    );
  }

  String _fmt(dynamic v) {
    final n = int.tryParse(v?.toString() ?? '0') ?? 0;
    if (n >= 1000000) return '${(n/1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n/1000).toStringAsFixed(0)}K';
    return n.toString();
  }

  Widget _chip(String label, String value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
    child: Text('$label: $value', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
  );

  Widget _emptyState() => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: const [
      SizedBox(height: 80),
      Icon(Icons.inventory_2_outlined, size: 64, color: Color(0xFF0891B2)),
      SizedBox(height: 16),
      Text('No bulk tank entries', textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
      SizedBox(height: 8),
      Text('Tap + to add today\'s tank reading', textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, color: Color(0xFF64748B))),
    ],
  );
}
