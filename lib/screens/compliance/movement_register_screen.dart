import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/compliance_service.dart';
import '../../widgets/cow_tag_autocomplete.dart';

class MovementRegisterScreen extends StatefulWidget {
  const MovementRegisterScreen({super.key});
  @override
  State<MovementRegisterScreen> createState() => _MovementRegisterScreenState();
}

class _MovementRegisterScreenState extends State<MovementRegisterScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _types = ['all', 'purchase', 'sale', 'transfer', 'death', 'birth', 'loan_in', 'loan_out'];

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ComplianceService.getMovements(
      movementType: _filter == 'all' ? null : _filter,
      animalTag: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() { _items = data; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white, elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Movement Register',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Color(0xFF2563EB)), onPressed: _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFF2563EB),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Record', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
      body: Column(children: [
        // Search bar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Search by animal tag…',
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(icon: const Icon(Icons.clear, size: 18), onPressed: () { _searchCtrl.clear(); _load(); })
                  : null,
              filled: true, fillColor: const Color(0xFFF8FAFC),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            onSubmitted: (_) => _load(),
          ),
        ),
        // Filter chips
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _types.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final t = _types[i];
              final selected = t == _filter;
              return GestureDetector(
                onTap: () { setState(() => _filter = t); _load(); },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFF2563EB) : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: selected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)),
                  ),
                  child: Text(
                    t == 'all' ? 'All' : ComplianceService.movementTypeLabel(t),
                    style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : const Color(0xFF64748B),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // List
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF2563EB)))
              : _items.isEmpty
                  ? _emptyState()
                  : RefreshIndicator(
                      color: const Color(0xFF2563EB),
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: _items.length,
                        itemBuilder: (_, i) => _card(_items[i]),
                      ),
                    ),
        ),
      ]),
    );
  }

  Widget _card(Map<String, dynamic> item) {
    final type = item['movement_type']?.toString() ?? '';
    final isIn = ['purchase', 'birth', 'loan_in'].contains(type);
    final color = isIn ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final bg = isIn ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(isIn ? Icons.arrow_downward : Icons.arrow_upward, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Tag: ${item['animal_tag'] ?? '?'}',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
                child: Text(ComplianceService.movementTypeLabel(type),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
              ),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.calendar_today_outlined, size: 13, color: Color(0xFF64748B)),
              const SizedBox(width: 4),
              Flexible(child: Text(_fmtDate(item['movement_date']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
              if (item['counterparty_name'] != null && item['counterparty_name'].toString().isNotEmpty) ...[
                const SizedBox(width: 8),
                const Icon(Icons.person_outline, size: 13, color: Color(0xFF64748B)),
                const SizedBox(width: 3),
                Expanded(child: Text(item['counterparty_name'].toString(),
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    overflow: TextOverflow.ellipsis)),
              ],
            ]),
            if (item['from_location'] != null || item['to_location'] != null) ...[
              const SizedBox(height: 4),
              Text(
                [
                  if (item['from_location'] != null) 'From: ${item['from_location']}',
                  if (item['to_location'] != null) 'To: ${item['to_location']}',
                ].join('  →  '),
                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ],
          ])),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => _deleteConfirm(item['id'].toString()),
          ),
        ]),
      ),
    );
  }

  void _showAddDialog() {
    String type = 'purchase';
    String animalType = 'cow';
    String animalTag = '';
    final fromCtrl = TextEditingController();
    final toCtrl = TextEditingController();
    final partyCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));

    final typeOptions = ['purchase', 'sale', 'transfer', 'death', 'birth', 'loan_in', 'loan_out'];
    final animalTypes = ['cow', 'calf', 'bull', 'heifer'];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Add Movement Record'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: 'Movement Type*', border: OutlineInputBorder(), isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
              items: typeOptions.map((t) => DropdownMenuItem(value: t, child: Text(ComplianceService.movementTypeLabel(t)))).toList(),
              onChanged: (v) => setSt(() => type = v!),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: CowTagAutocomplete(
                label: 'Animal Tag*',
                onSelected: (tag) => setSt(() => animalTag = tag),
              )),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: animalType,
                decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder(), isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                items: animalTypes.map((t) => DropdownMenuItem(value: t, child: Text(t[0].toUpperCase() + t.substring(1)))).toList(),
                onChanged: (v) => setSt(() => animalType = v!),
              )),
            ]),
            const SizedBox(height: 10),
            InkWell(
              onTap: () async {
                final p = await showDatePicker(context: ctx, initialDate: DateTime.now(),
                    firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));
                if (p != null) {
                  setSt(() {
                    date = DateFormat('yyyy-MM-dd').format(p);
                    dateCtrl.text = DateFormat('dd/MM/yyyy').format(p);
                  });
                }
              },
              child: IgnorePointer(child: _tf(dateCtrl, 'Date')),
            ),
            const SizedBox(height: 10),
            _tf(partyCtrl, 'Buyer / Seller / Source'),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _tf(fromCtrl, 'From Location')),
              const SizedBox(width: 8),
              Expanded(child: _tf(toCtrl, 'To Location')),
            ]),
            const SizedBox(height: 10),
            _tf(refCtrl, 'Reference No.'),
            const SizedBox(height: 10),
            _tf(notesCtrl, 'Notes (optional)'),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
              onPressed: () async {
                if (animalTag.isEmpty) return;
                Navigator.pop(ctx);
                await ComplianceService.addMovement({
                  'animal_tag': animalTag,
                  'animal_type': animalType,
                  'movement_type': type,
                  'movement_date': date,
                  'from_location': fromCtrl.text.trim().isEmpty ? null : fromCtrl.text.trim(),
                  'to_location': toCtrl.text.trim().isEmpty ? null : toCtrl.text.trim(),
                  'counterparty_name': partyCtrl.text.trim().isEmpty ? null : partyCtrl.text.trim(),
                  'reference_number': refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                });
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteConfirm(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Record'),
        content: const Text('Remove this movement record? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626)))),
        ],
      ),
    ) ?? false;
    if (ok) { await ComplianceService.deleteMovement(id); _load(); }
  }

  Widget _tf(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(), isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  Widget _emptyState() {
    return Center(child: Padding(
      padding: const EdgeInsets.all(40),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(40)),
          child: const Icon(Icons.swap_horiz_rounded, size: 40, color: Color(0xFF2563EB)),
        ),
        const SizedBox(height: 20),
        const Text('No Movements Recorded',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        const SizedBox(height: 8),
        Text(
          _filter == 'all'
              ? 'Tap the + button to record animal purchases, sales, transfers and other movements.'
              : 'No ${ComplianceService.movementTypeLabel(_filter).toLowerCase()} records found.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
        ),
      ]),
    ));
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(d.toString())); }
    catch (_) { return d.toString(); }
  }
}
