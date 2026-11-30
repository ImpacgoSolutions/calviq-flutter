import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/breeding_service.dart';
import '../../services/ocr_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';
import 'package:dio/dio.dart';

class BullManagementScreen extends StatefulWidget {
  const BullManagementScreen({super.key});
  @override
  State<BullManagementScreen> createState() => _BullManagementScreenState();
}

class _BullManagementScreenState extends State<BullManagementScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;
  List<Map<String, dynamic>> _bulls = [];
  List<Map<String, dynamic>> _semen = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _tabs.addListener(() { if (!_tabs.indexIsChanging) setState(() {}); });
    _load();
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      BreedingService.getBulls(),
      BreedingService.getSemen(),
    ]);
    if (!mounted) return;
    setState(() {
      _bulls = results[0];
      _semen = results[1];
      _loading = false;
    });
  }

  int get _totalStraws => _semen.fold(0, (s, i) => s + ((i['straw_count'] as num?)?.toInt() ?? 0));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor, elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('breeding_bull_management'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
        bottom: TabBar(
          controller: _tabs,
          labelColor: const Color(0xFF7C3AED),
          unselectedLabelColor: context.textSecondary,
          indicatorColor: const Color(0xFF7C3AED),
          tabs: [
            Tab(text: 'Bulls (${_bulls.length})'),
            Tab(text: 'Semen ($_totalStraws straws)'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _tabs.index == 0 ? _showAddBullDialog : _showAddSemenDialog,
        backgroundColor: const Color(0xFF7C3AED),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          _tabs.index == 0 ? 'common_add'.tr() : 'common_add'.tr(),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF7C3AED)))
          : TabBarView(
              controller: _tabs,
              children: [_buildBullsTab(), _buildSemenTab()],
            ),
    );
  }

  Widget _buildBullsTab() {
    if (_bulls.isEmpty) return const EmptyStateWidget(
      icon: Icons.pets,
      title: 'No Bulls Registered',
      subtitle: 'Add bulls to your herd to track breeding performance and records.',
    );
    return RefreshIndicator(
      color: const Color(0xFF7C3AED),
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: _bulls.length,
        itemBuilder: (_, i) => _bullCard(_bulls[i]),
      ),
    );
  }

  Widget _buildSemenTab() {
    if (_semen.isEmpty) return const EmptyStateWidget(
      icon: Icons.science_outlined,
      title: 'No Bulls Registered',
      subtitle: 'Add bulls to your herd to track breeding performance and records.',
    );
    return Column(children: [
      // Summary strip
      Container(
        color: context.cardColor,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          _sumChip('Total Batches', '${_semen.length}', const Color(0xFF7C3AED), context.purpleBgColor),
          const SizedBox(width: 8),
          _sumChip('Total Straws', '$_totalStraws', const Color(0xFF2563EB), context.infoBgColor),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          color: const Color(0xFF7C3AED),
          onRefresh: _load,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: _semen.length,
            itemBuilder: (_, i) => _semenCard(_semen[i]),
          ),
        ),
      ),
    ]);
  }

  Widget _bullCard(Map<String, dynamic> bull) {
    final isActive = bull['is_active'] == true;
    final straws = (bull['total_straws'] as num?)?.toInt() ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: isActive ? context.purpleBgColor : context.neutralBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.male, color: isActive ? const Color(0xFF7C3AED) : const Color(0xFF94A3B8), size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(
                bull['name'] != null && bull['name'].toString().isNotEmpty
                    ? bull['name'].toString()
                    : 'Tag: ${bull['tag_number'] ?? '?'}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary),
              )),
              if (!isActive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: context.neutralBgColor, borderRadius: BorderRadius.circular(6)),
                  child: const Text('Inactive', style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
                ),
            ]),
            const SizedBox(height: 3),
            Wrap(spacing: 8, children: [
              Text('# ${bull['tag_number'] ?? '?'}',
                  style: TextStyle(fontSize: 12, color: context.textSecondary)),
              if (bull['breed'] != null && bull['breed'].toString().isNotEmpty)
                Text('• ${bull['breed']}', style: TextStyle(fontSize: 12, color: context.textSecondary)),
              if (straws > 0)
                Text('• $straws straws',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF7C3AED), fontWeight: FontWeight.w600)),
            ]),
          ])),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
            onPressed: () => _deleteBull(bull['id'].toString()),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      ),
    );
  }

  Widget _semenCard(Map<String, dynamic> item) {
    final straws = (item['straw_count'] as num?)?.toInt() ?? 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(color: context.infoBgColor, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.science_outlined, color: Color(0xFF2563EB), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              item['bull_name'] != null && item['bull_name'].toString().isNotEmpty
                  ? item['bull_name'].toString()
                  : 'Unknown Bull',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary),
            ),
            const SizedBox(height: 3),
            Wrap(spacing: 8, children: [
              if (item['breed'] != null && item['breed'].toString().isNotEmpty)
                Text(item['breed'].toString(), style: TextStyle(fontSize: 12, color: context.textSecondary)),
              if (item['supplier'] != null && item['supplier'].toString().isNotEmpty)
                Text('• ${item['supplier']}', style: TextStyle(fontSize: 12, color: context.textSecondary)),
              if (item['batch_number'] != null && item['batch_number'].toString().isNotEmpty)
                Text('Batch: ${item['batch_number']}', style: TextStyle(fontSize: 12, color: context.textSecondary)),
            ]),
            if (item['purchase_date'] != null) ...[
              const SizedBox(height: 2),
              Text('Purchased: ${_fmtDate(item['purchase_date'])}',
                  style: TextStyle(fontSize: 11, color: context.textSecondary)),
            ],
          ])),
          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$straws',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF2563EB))),
            Text('straws', style: TextStyle(fontSize: 10, color: context.textSecondary)),
          ]),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
            onPressed: () => _deleteSemen(item['id'].toString()),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ]),
      ),
    );
  }

  Widget _sumChip(String label, String value, Color color, Color bg) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8))),
      ]),
    ));
  }

  void _showAddBullDialog() {
    final tagCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final breedCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    bool isActive = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text('common_add'.tr()),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: _tf(tagCtrl, 'Tag Number*')),
              const SizedBox(width: 8),
              Expanded(child: _tf(nameCtrl, 'Name')),
            ]),
            const SizedBox(height: 10),
            _tf(breedCtrl, 'Breed'),
            const SizedBox(height: 10),
            _tf(notesCtrl, 'Notes'),
            const SizedBox(height: 8),
            Row(children: [
              Text('Active', style: TextStyle(fontSize: 14, color: context.textPrimary)),
              const Spacer(),
              Switch(
                value: isActive,
                activeTrackColor: const Color(0xFF7C3AED),
                onChanged: (v) => setSt(() => isActive = v),
              ),
            ]),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), foregroundColor: Colors.white),
              onPressed: () async {
                if (tagCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await BreedingService.addBull({
                  'tag_number': tagCtrl.text.trim(),
                  'name': nameCtrl.text.trim().isEmpty ? null : nameCtrl.text.trim(),
                  'breed': breedCtrl.text.trim().isEmpty ? null : breedCtrl.text.trim(),
                  'is_active': isActive,
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                });
                _load();
              },
              child: Text('common_save'.tr()),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddSemenDialog() {
    final bullNameCtrl = TextEditingController();
    final breedCtrl = TextEditingController();
    final strawCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final batchCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    String? selectedBullId;
    String date = '';
    final dateCtrl = TextEditingController();
    bool ocrBusy = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          Future<void> runOcr() async {
            setSt(() => ocrBusy = true);
            try {
              final file = await OcrService.pickFile();
              if (file == null) { setSt(() => ocrBusy = false); return; }
              final result = await OcrService.extract(file, type: 'semen_cert');
              final f = result.fields;
              setSt(() {
                ocrBusy = false;
                if (f['batch_number'] != null) batchCtrl.text = f['batch_number']!;
                if (f['supplier'] != null) supplierCtrl.text = f['supplier']!;
                if (f['straw_count'] != null) strawCtrl.text = f['straw_count']!;
                if (f['cost_per_straw'] != null) costCtrl.text = f['cost_per_straw']!;
                if (f['bull_name'] != null && bullNameCtrl.text.isEmpty) bullNameCtrl.text = f['bull_name']!;
                if (f['breed'] != null && breedCtrl.text.isEmpty) breedCtrl.text = f['breed']!;
                if (f['purchase_date'] != null) {
                  try {
                    final p = f['purchase_date']!.split('/');
                    if (p.length == 3) {
                      final yr = p[2].length == 2 ? '20${p[2]}' : p[2];
                      final d = DateTime(int.parse(yr), int.parse(p[1]), int.parse(p[0]));
                      date = DateFormat('yyyy-MM-dd').format(d);
                      dateCtrl.text = DateFormat('dd/MM/yyyy').format(d);
                    }
                  } catch (_) {}
                }
              });
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Scanned ${result.foundCount} field(s) from delivery cert'),
                      backgroundColor: const Color(0xFF16A34A)));
              }
            } on OcrException catch (e) {
              setSt(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(e.message), backgroundColor: const Color(0xFFDC2626)));
            } on DioException catch (e) {
              setSt(() => ocrBusy = false);
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Network error: ${e.message ?? 'Unknown'}'), backgroundColor: const Color(0xFFDC2626)));
            }
          }

          return AlertDialog(
            title: const Text('Add Semen Batch'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              // OCR scan button
              GestureDetector(
                onTap: ocrBusy ? null : runOcr,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFF9F67FA)]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ocrBusy
                      ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                          SizedBox(width: 8),
                          Text('Scanning...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                        ])
                      : const Row(children: [
                          Icon(Icons.document_scanner_outlined, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Scan Delivery Certificate', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                            Text('Auto-fills: batch, supplier, straws, cost, date', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ])),
                          Icon(Icons.chevron_right, color: Colors.white70, size: 16),
                        ]),
                ),
              ),
              const SizedBox(height: 12),
              if (_bulls.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  value: selectedBullId,
                  decoration: const InputDecoration(labelText: 'Bull (optional)', border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                  items: [
                    const DropdownMenuItem<String>(value: null, child: Text('— External / Unknown —')),
                    ..._bulls.map((b) => DropdownMenuItem(
                      value: b['id']?.toString(),
                      child: Text('${b['tag_number']} ${b['name'] != null ? '(${b['name']})' : ''}'),
                    )),
                  ],
                  onChanged: (v) {
                    setSt(() {
                      selectedBullId = v;
                      if (v != null) {
                        final bull = _bulls.firstWhere((b) => b['id']?.toString() == v, orElse: () => {});
                        if (bull.isNotEmpty) {
                          bullNameCtrl.text = bull['name']?.toString() ?? bull['tag_number']?.toString() ?? '';
                          breedCtrl.text = bull['breed']?.toString() ?? '';
                        }
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],
              _tf(bullNameCtrl, 'Bull Name'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _tf(breedCtrl, 'Breed')),
                const SizedBox(width: 8),
                Expanded(child: _tf(strawCtrl, 'Straw Count*', num: true)),
              ]),
              const SizedBox(height: 10),
              _tf(supplierCtrl, 'Supplier'),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _tf(batchCtrl, 'Batch No.')),
                const SizedBox(width: 8),
                Expanded(child: _tf(costCtrl, 'Cost/straw (₹)', num: true)),
              ]),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(context: ctx, initialDate: DateTime.now(),
                      firstDate: DateTime(2010), lastDate: DateTime.now());
                  if (p != null) {
                    setSt(() {
                      date = DateFormat('yyyy-MM-dd').format(p);
                      dateCtrl.text = DateFormat('dd/MM/yyyy').format(p);
                    });
                  }
                },
                child: IgnorePointer(child: _tf(dateCtrl, 'Purchase Date')),
              ),
            ])),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), foregroundColor: Colors.white),
                onPressed: () async {
                  if (strawCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx);
                  await BreedingService.addSemen({
                    'bull_id': selectedBullId,
                    'bull_name': bullNameCtrl.text.trim().isEmpty ? null : bullNameCtrl.text.trim(),
                    'breed': breedCtrl.text.trim().isEmpty ? null : breedCtrl.text.trim(),
                    'straw_count': int.tryParse(strawCtrl.text) ?? 1,
                    'supplier': supplierCtrl.text.trim().isEmpty ? null : supplierCtrl.text.trim(),
                    'batch_number': batchCtrl.text.trim().isEmpty ? null : batchCtrl.text.trim(),
                    'cost_per_straw': double.tryParse(costCtrl.text),
                    'purchase_date': date.isEmpty ? null : date,
                  });
                  _load();
                },
                child: Text('common_save'.tr()),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteBull(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('common_delete'.tr()),
        content: const Text('Remove this bull record? Semen records linked to this bull will remain.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await BreedingService.deleteBull(id); _load(); }
  }

  Future<void> _deleteSemen(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Semen Batch'),
        content: const Text('Remove this semen batch record?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('common_cancel'.tr())),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await BreedingService.deleteSemen(id); _load(); }
  }

  Widget _tf(TextEditingController c, String label, {bool num = false}) {
    return TextField(
      controller: c,
      keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label, border: const OutlineInputBorder(), isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
