import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/milk_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/ocr_dialog_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class BulkTankScreen extends StatefulWidget {
  const BulkTankScreen({super.key});
  @override
  State<BulkTankScreen> createState() => _BulkTankScreenState();
}

class _BulkTankScreenState extends State<BulkTankScreen> {
  // Server-side pagination: entries of the last 30 days are loaded 50 at a
  // time as the user scrolls (newest first, same as before).
  final _list = PaginatedListController(endpoint: '/bulk-tank', filters: const {'days': '30'});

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

  /// Reloads page 1 (on open, pull-to-refresh and after add / delete).
  Future<void> _load() => _list.refresh();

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
      backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('milk_bulk_tank'.tr(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
              ]),
              const SizedBox(height: 12),
              OcrDialogButton(
                type: 'milk_slip',
                color: const Color(0xFF0891B2),
                onExtracted: (f) => setS(() {
                  if (f['date']         != null) dateCtrl.text  = f['date']!;
                  if (f['volume_liters']!= null) volCtrl.text   = f['volume_liters']!;
                  if (f['fat_pct']      != null) fatCtrl.text   = f['fat_pct']!;
                  if (f['snf_pct']      != null) protCtrl.text  = f['snf_pct']!;
                  if (f['scc']          != null) sccCtrl.text   = f['scc']!;
                  if (f['temperature_c']!= null) tempCtrl.text  = f['temperature_c']!;
                }),
              ),
              const SizedBox(height: 10),
              _field(dateCtrl, 'health_date'.tr(), 'yyyy-MM-dd', TextInputType.datetime),
              const SizedBox(height: 10),
              _field(volCtrl, 'Volume (Litres) *', 'e.g. 1200.5', const TextInputType.numberWithOptions(decimal: true)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(fatCtrl, 'entry_fat'.tr(), '3.8', const TextInputType.numberWithOptions(decimal: true))),
                const SizedBox(width: 10),
                Expanded(child: _field(protCtrl, 'entry_protein'.tr(), '3.2', const TextInputType.numberWithOptions(decimal: true))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _field(sccCtrl, 'entry_scc'.tr(), '150000', TextInputType.number)),
                const SizedBox(width: 10),
                Expanded(child: _field(tempCtrl, 'Temp °C', '4.0', const TextInputType.numberWithOptions(decimal: true))),
              ]),
              const SizedBox(height: 10),
              _field(notesCtrl, 'health_notes'.tr(), 'Optional', TextInputType.text, maxLines: 2),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: saving ? null : () async {
                    if (volCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Volume is required'), backgroundColor: const Color(0xFFDC2626)));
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
                      SnackBar(content: Text('common_failed'.tr()), backgroundColor: const Color(0xFFDC2626)));
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0891B2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: saving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text('common_save'.tr(), style: const TextStyle(fontWeight: FontWeight.w700)),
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
          borderSide: BorderSide(color: context.borderColor),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        labelStyle: const TextStyle(fontSize: 13),
        filled: true, fillColor: context.inputFillColor,
      ),
      style: const TextStyle(fontSize: 14),
    );

  Future<void> _delete(String id) async {
    final ok = await MilkService.deleteBulkTankEntry(id);
    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _list.items;
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        Expanded(child: !_list.hasStarted || (_list.isLoading && entries.isEmpty)
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF0891B2)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF0891B2),
              child: entries.isEmpty
                ? (_list.hasError ? _buildError() : _emptyState())
                : NotificationListener<ScrollNotification>(
                    onNotification: _list.onScroll,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: entries.length + (_list.hasNext || _list.hasError ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => i < entries.length
                          ? _entryCard(entries[i])
                          : _buildListFooter(),
                    ),
                  ),
            )),
      ])),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: Text('common_add'.tr()),
        backgroundColor: const Color(0xFF0891B2),
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('milk_bulk_tank'.tr(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('Last 30 days', style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]))),
      const SizedBox(width: 44, height: 44),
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
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: context.skyBgColor, borderRadius: BorderRadius.circular(6)),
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
                PopupMenuItem(value: 'delete', child: Row(children: [
                  const Icon(Icons.delete_outline, size: 16, color: Color(0xFFDC2626)),
                  const SizedBox(width: 8),
                  Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626))),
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
              style: TextStyle(fontSize: 11, color: context.textSecondary), maxLines: 2, overflow: TextOverflow.ellipsis),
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

  // ─── Pagination footer / error ──────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF0891B2)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFF0891B2))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF0891B2))),
      ),
    );
  }

  Widget _buildError() => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
              const SizedBox(height: 8),
              Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
              const SizedBox(height: 8),
              TextButton(onPressed: _list.retry, child: const Text('Retry')),
            ]),
          ),
        ],
      );

  Widget _emptyState() => const EmptyStateWidget(
    icon: Icons.water_outlined,
    title: 'No Bulk Tank Records',
    subtitle: 'Daily bulk tank readings and collection data will appear here.',
  );
}
