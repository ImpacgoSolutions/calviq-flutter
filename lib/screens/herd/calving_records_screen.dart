import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import '../../services/calving_service.dart';

class CalvingRecordsScreen extends StatefulWidget {
  const CalvingRecordsScreen({super.key});

  @override
  State<CalvingRecordsScreen> createState() => _CalvingRecordsScreenState();
}

class _CalvingRecordsScreenState extends State<CalvingRecordsScreen> {
  List<Map<String, dynamic>> _calvings = [];
  bool _loading = true;
  final _searchCtrl = TextEditingController();

  static const _teal = Color(0xFF059669);
  static const _tealBg = Color(0xFFDCFCE7);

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
    final data = await CalvingService.getCalvings(
      cowTag: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _calvings = data;
      _loading = false;
    });
  }

  int get _totalCalvings => _calvings.length;

  int get _thisMonth {
    final now = DateTime.now();
    return _calvings.where((c) {
      final d = DateTime.tryParse(c['calving_date']?.toString() ?? '');
      return d != null && d.year == now.year && d.month == now.month;
    }).length;
  }

  int get _aliveThisMonth {
    final now = DateTime.now();
    return _calvings.where((c) {
      final d = DateTime.tryParse(c['calving_date']?.toString() ?? '');
      return d != null && d.year == now.year && d.month == now.month && (c['calf_alive'] == true);
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Calving Records',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _teal),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: _teal,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Record Calving',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by cow tag…',
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          _load();
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (_) => _load(),
            ),
          ),
          // Summary strip
          if (!_loading)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  _statBox('Total', _totalCalvings.toString(), const Color(0xFF0EA5E9), const Color(0xFFE0F2FE)),
                  const SizedBox(width: 10),
                  _statBox('This Month', _thisMonth.toString(), _teal, _tealBg),
                  const SizedBox(width: 10),
                  _statBox('Alive This Month', _aliveThisMonth.toString(), const Color(0xFF16A34A), const Color(0xFFDCFCE7)),
                ],
              ),
            ),
          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _teal))
                : _calvings.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        color: _teal,
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          itemCount: _calvings.length,
                          itemBuilder: (_, i) => _card(_calvings[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, Color color, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> item) {
    final ease = item['calving_ease']?.toString() ?? 'normal';
    final easeColors = _easeColors(ease);
    final iconColor = easeColors.$1;
    final iconBg = easeColors.$2;
    final easeIcon = _easeIcon(ease);

    final cowTag = item['cow_tag']?.toString() ?? item['tag_number']?.toString() ?? '—';
    final calvingDate = _fmtDate(item['calving_date']);
    final calfTag = item['calf_tag']?.toString() ?? '';
    final calfSex = item['calf_sex']?.toString() ?? 'unknown';
    final birthWeight = item['birth_weight'];
    final calfAlive = item['calf_alive'] == true;
    final colostrumGiven = item['colostrum_given'] == true;
    final complications = item['complications']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
              child: Icon(easeIcon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cow tag + ease chip
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          cowTag,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                        ),
                      ),
                      _easeChip(ease, iconColor, iconBg),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // Date
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 13, color: Color(0xFF64748B)),
                      const SizedBox(width: 4),
                      Text(
                        calvingDate,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Calf row
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (calfTag.isNotEmpty)
                        _chip('Tag: $calfTag', const Color(0xFF475569), const Color(0xFFF1F5F9)),
                      _sexChip(calfSex),
                      if (birthWeight != null && birthWeight.toString().isNotEmpty)
                        _chip('${birthWeight}kg', const Color(0xFF475569), const Color(0xFFF1F5F9)),
                      calfAlive
                          ? _chip('Calf Alive', const Color(0xFF16A34A), const Color(0xFFDCFCE7))
                          : _chip('Stillbirth', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
                      if (calfAlive && colostrumGiven)
                        _chip('Colostrum ✓', const Color(0xFF2563EB), const Color(0xFFDBEAFE)),
                    ],
                  ),
                  // Complications
                  if (complications.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Complications: $complications',
                      style: const TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => _deleteConfirm(item['id']?.toString() ?? ''),
            ),
          ],
        ),
      ),
    );
  }

  Widget _easeChip(String ease, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        CalvingService.easelabel(ease),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _chip(String label, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget _sexChip(String sex) {
    switch (sex) {
      case 'male':
        return _chip('M', const Color(0xFF2563EB), const Color(0xFFDBEAFE));
      case 'female':
        return _chip('F', const Color(0xFFDB2777), const Color(0xFFFCE7F3));
      default:
        return _chip('Unknown', const Color(0xFF64748B), const Color(0xFFF1F5F9));
    }
  }

  (Color, Color) _easeColors(String ease) {
    switch (ease) {
      case 'assisted':
        return (const Color(0xFFD97706), const Color(0xFFFEF3C7));
      case 'difficult':
        return (const Color(0xFFEA580C), const Color(0xFFFFEDD5));
      case 'caesarean':
        return (const Color(0xFFDC2626), const Color(0xFFFEE2E2));
      default:
        return (const Color(0xFF16A34A), const Color(0xFFDCFCE7));
    }
  }

  IconData _easeIcon(String ease) {
    switch (ease) {
      case 'assisted':
        return Icons.pan_tool_outlined;
      case 'difficult':
        return Icons.warning_amber_rounded;
      case 'caesarean':
        return Icons.local_hospital;
      default:
        return Icons.child_friendly;
    }
  }

  void _showAddDialog() {
    String cowTag = '';
    final calfTagCtrl = TextEditingController();
    final weightCtrl = TextEditingController();
    final complicationsCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: DateFormat('dd MMM yyyy').format(DateTime.now()));
    String date = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String ease = 'normal';
    String calfSex = 'female';
    bool calfAlive = true;
    bool colostrumGiven = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Record Calving', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CowTagAutocomplete(
                  onSelected: (tag) {
                    setSt(() {
                      cowTag = tag;
                      final existingCount = _calvings
                          .where((c) =>
                              (c['cow_tag']?.toString() ?? '') == tag)
                          .length;
                      calfTagCtrl.text =
                          '$tag-C${(existingCount + 1).toString().padLeft(2, '0')}';
                    });
                  },
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      setSt(() {
                        date = DateFormat('yyyy-MM-dd').format(picked);
                        dateCtrl.text = DateFormat('dd MMM yyyy').format(picked);
                      });
                    }
                  },
                  child: IgnorePointer(child: _dialogTf(dateCtrl, 'Calving Date*')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: ease,
                  decoration: const InputDecoration(
                    labelText: 'Calving Ease',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'normal', child: Text('Normal')),
                    DropdownMenuItem(value: 'assisted', child: Text('Assisted')),
                    DropdownMenuItem(value: 'difficult', child: Text('Difficult')),
                    DropdownMenuItem(value: 'caesarean', child: Text('Caesarean')),
                  ],
                  onChanged: (v) => setSt(() => ease = v!),
                ),
                const SizedBox(height: 10),
                _dialogTf(calfTagCtrl, 'Calf Tag (optional)'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: calfSex,
                  decoration: const InputDecoration(
                    labelText: 'Calf Sex',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'female', child: Text('Female')),
                    DropdownMenuItem(value: 'male', child: Text('Male')),
                    DropdownMenuItem(value: 'unknown', child: Text('Unknown')),
                  ],
                  onChanged: (v) => setSt(() => calfSex = v!),
                ),
                const SizedBox(height: 10),
                _dialogTf(weightCtrl, 'Birth Weight kg (optional)', keyboardType: TextInputType.number),
                const SizedBox(height: 10),
                // Calf Alive toggle
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Calf Alive', style: TextStyle(fontSize: 14, color: Color(0xFF1E293B))),
                    Switch(
                      value: calfAlive,
                      activeColor: _teal,
                      onChanged: (v) => setSt(() => calfAlive = v),
                    ),
                  ],
                ),
                // Colostrum toggle — only if alive
                if (calfAlive)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Colostrum Given', style: TextStyle(fontSize: 14, color: Color(0xFF1E293B))),
                      Switch(
                        value: colostrumGiven,
                        activeColor: const Color(0xFF2563EB),
                        onChanged: (v) => setSt(() => colostrumGiven = v),
                      ),
                    ],
                  ),
                const SizedBox(height: 4),
                _dialogTf(complicationsCtrl, 'Complications (optional)'),
                const SizedBox(height: 10),
                _dialogTf(notesCtrl, 'Notes (optional)'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (cowTag.trim().isEmpty) return;
                Navigator.pop(ctx);
                await CalvingService.addCalving({
                  'cow_tag': cowTag.trim(),
                  'calving_date': date,
                  'calving_ease': ease,
                  'calf_tag': calfTagCtrl.text.trim().isEmpty ? null : calfTagCtrl.text.trim(),
                  'calf_sex': calfSex,
                  'birth_weight': weightCtrl.text.trim().isEmpty
                      ? null
                      : double.tryParse(weightCtrl.text.trim()),
                  'calf_alive': calfAlive,
                  'colostrum_given': calfAlive ? colostrumGiven : false,
                  'complications': complicationsCtrl.text.trim().isEmpty ? null : complicationsCtrl.text.trim(),
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                });
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Calving saved. Cow removed from Dry Cow list automatically. Birth movement record created.',
                    ),
                    backgroundColor: Color(0xFF059669),
                  ),
                );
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
    if (id.isEmpty) return;
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Record'),
            content: const Text('Remove this calving record? This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete', style: TextStyle(color: Color(0xFFDC2626))),
              ),
            ],
          ),
        ) ??
        false;
    if (ok) {
      await CalvingService.deleteCalving(id);
      if (!mounted) return;
      _load();
    }
  }

  Widget _dialogTf(TextEditingController c, String label,
      {TextInputType keyboardType = TextInputType.text}) {
    return TextField(
      controller: c,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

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
                color: _tealBg,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.child_friendly_outlined, size: 40, color: _teal),
            ),
            const SizedBox(height: 20),
            const Text(
              'No calving records yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap + to record a calving event.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
            ),
          ],
        ),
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
