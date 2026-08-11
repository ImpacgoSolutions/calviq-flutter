import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import 'package:dfms/widgets/staff_dropdown.dart';
import '../../services/breeding_service.dart';

class InseminationLogScreen extends StatefulWidget {
  const InseminationLogScreen({super.key});

  @override
  State<InseminationLogScreen> createState() => _InseminationLogScreenState();
}

class _InseminationLogScreenState extends State<InseminationLogScreen> {
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;
  String _filter = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final outcome = _filter == 'all' ? null : _filter;
    final data = await BreedingService.getInseminations(outcome: outcome);
    if (!mounted) return;
    setState(() {
      _events = data;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _filtered {
    final query = _searchCtrl.text.trim().toLowerCase();
    if (query.isEmpty) return _events;
    return _events.where((e) {
      final tag = (e['cow_tag'] ?? '').toString().toLowerCase();
      return tag.contains(query);
    }).toList();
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
          'AI / Insemination Log',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF7C3AED)),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddEventDialog,
        backgroundColor: const Color(0xFF7C3AED),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Log Event',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          _buildFiltersAndSearch(),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF7C3AED),
                    ),
                  )
                : _filtered.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        color: const Color(0xFF7C3AED),
                        onRefresh: _load,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                          itemCount: _filtered.length,
                          itemBuilder: (_, i) => _eventCard(_filtered[i]),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFiltersAndSearch() {
    final filters = [
      ('all', 'All'),
      ('pending', 'Pending'),
      ('confirmed_pregnant', 'Confirmed Pregnant'),
      ('not_pregnant', 'Not Pregnant'),
    ];

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: filters.map((f) {
                final selected = _filter == f.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(
                      f.$2,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : const Color(0xFF64748B),
                      ),
                    ),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _filter = f.$1);
                      _load();
                    },
                    selectedColor: const Color(0xFF7C3AED),
                    backgroundColor: const Color(0xFFF1F5F9),
                    checkmarkColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? const Color(0xFF7C3AED) : const Color(0xFFE2E8F0),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by cow tag…',
                hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18, color: Color(0xFF94A3B8)),
                        onPressed: () => _searchCtrl.clear(),
                        padding: EdgeInsets.zero,
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF7C3AED)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventCard(Map<String, dynamic> event) {
    final outcome = event['outcome']?.toString() ?? 'pending';
    final method = event['method']?.toString();
    final cowTag = event['cow_tag']?.toString() ?? '?';
    final insemDate = event['insemination_date']?.toString();
    final bullSemen = event['bull_semen']?.toString();
    final technician = event['technician']?.toString();
    final id = event['id']?.toString() ?? '';

    Color iconColor;
    Color iconBg;
    IconData iconData;

    switch (outcome) {
      case 'confirmed_pregnant':
        iconColor = const Color(0xFF16A34A);
        iconBg = const Color(0xFFDCFCE7);
        iconData = Icons.check_circle_outline;
        break;
      case 'not_pregnant':
        iconColor = const Color(0xFFDC2626);
        iconBg = const Color(0xFFFEE2E2);
        iconData = Icons.cancel_outlined;
        break;
      default:
        iconColor = const Color(0xFFD97706);
        iconBg = const Color(0xFFFEF3C7);
        iconData = Icons.schedule;
    }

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
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconData, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Cow: $cowTag',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      _outcomeChip(outcome),
                    ],
                  ),
                  if (insemDate != null && insemDate.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      _fmtDate(insemDate),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _methodChip(method),
                      if (bullSemen != null && bullSemen.isNotEmpty)
                        _infoChip(Icons.male, bullSemen, const Color(0xFF7C3AED), const Color(0xFFEDE9FE)),
                      if (technician != null && technician.isNotEmpty)
                        _infoChip(Icons.person_outline, technician, const Color(0xFF2563EB), const Color(0xFFDBEAFE)),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: Color(0xFF7C3AED), size: 20),
                  onPressed: () => _showUpdateOutcomeDialog(event),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Update Outcome',
                ),
                const SizedBox(height: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                  onPressed: () => _deleteEvent(id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Delete',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _outcomeChip(String outcome) {
    Color color;
    Color bg;
    switch (outcome) {
      case 'confirmed_pregnant':
        color = const Color(0xFF16A34A);
        bg = const Color(0xFFDCFCE7);
        break;
      case 'not_pregnant':
        color = const Color(0xFFDC2626);
        bg = const Color(0xFFFEE2E2);
        break;
      default:
        color = const Color(0xFFD97706);
        bg = const Color(0xFFFEF3C7);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        BreedingService.inseminationOutcomeLabel(outcome),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _methodChip(String? method) {
    final isNatural = method == 'natural';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isNatural ? const Color(0xFFECFDF5) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        BreedingService.inseminationMethodLabel(method),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isNatural ? const Color(0xFF059669) : const Color(0xFF3B82F6),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: color),
          ),
        ],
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
                color: const Color(0xFFEDE9FE),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.biotech_outlined, size: 40, color: Color(0xFF7C3AED)),
            ),
            const SizedBox(height: 20),
            const Text(
              'No insemination events',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap "Log Event" to record an AI or natural service event.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddEventDialog() {
    String cowTag = '';
    String technician = '';
    final bullSemenCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: DateFormat('dd/MM/yyyy').format(DateTime.now()));
    String dateValue = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String method = 'ai';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text(
            'Log Insemination Event',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CowTagAutocomplete(
                  onSelected: (tag) => cowTag = tag,
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2010),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      setSt(() {
                        dateValue = DateFormat('yyyy-MM-dd').format(picked);
                        dateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: TextField(
                      controller: dateCtrl,
                      decoration: InputDecoration(
                        labelText: 'Date*',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: Colors.grey.shade500),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: method,
                  decoration: const InputDecoration(
                    labelText: 'Method',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'ai', child: Text('Artificial Insemination')),
                    DropdownMenuItem(value: 'natural', child: Text('Natural Service')),
                  ],
                  onChanged: (v) => setSt(() => method = v ?? 'ai'),
                ),
                const SizedBox(height: 10),
                _tf(bullSemenCtrl, 'Bull / Semen (optional)'),
                const SizedBox(height: 10),
                StaffDropdown(
                  label: 'Technician',
                  onChanged: (name) => technician = name ?? '',
                  includeNoneOption: true,
                ),
                const SizedBox(height: 10),
                _tf(notesCtrl, 'Notes (optional)'),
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
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (cowTag.isEmpty) return;
                Navigator.pop(ctx);
                await BreedingService.addInsemination({
                  'cow_tag': cowTag,
                  'insemination_date': dateValue,
                  'method': method,
                  'bull_semen': bullSemenCtrl.text.trim().isEmpty ? null : bullSemenCtrl.text.trim(),
                  'technician': technician.isEmpty ? null : technician,
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  'outcome': 'pending',
                });
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pregnancy check task created for 60 days from now'),
                    backgroundColor: Color(0xFF16A34A),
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

  void _showUpdateOutcomeDialog(Map<String, dynamic> event) {
    final id = event['id']?.toString() ?? '';
    String outcome = event['outcome']?.toString() ?? 'pending';
    final checkDateCtrl = TextEditingController();
    String? checkDateValue;
    final notesCtrl = TextEditingController(
      text: event['notes']?.toString() ?? '',
    );

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text(
            'Update Outcome',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: outcome,
                  decoration: const InputDecoration(
                    labelText: 'Outcome',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'pending', child: Text('Pending')),
                    DropdownMenuItem(value: 'confirmed_pregnant', child: Text('Confirmed Pregnant')),
                    DropdownMenuItem(value: 'not_pregnant', child: Text('Not Pregnant')),
                  ],
                  onChanged: (v) => setSt(() => outcome = v ?? 'pending'),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2010),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                    );
                    if (picked != null) {
                      setSt(() {
                        checkDateValue = DateFormat('yyyy-MM-dd').format(picked);
                        checkDateCtrl.text = DateFormat('dd/MM/yyyy').format(picked);
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: TextField(
                      controller: checkDateCtrl,
                      decoration: InputDecoration(
                        labelText: 'Pregnancy Check Date (optional)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: Colors.grey.shade500),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _tf(notesCtrl, 'Notes (optional)'),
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
                backgroundColor: const Color(0xFF7C3AED),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                final payload = <String, dynamic>{
                  'outcome': outcome,
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                };
                if (checkDateValue != null) payload['pregnancy_check_date'] = checkDateValue;
                await BreedingService.updateInsemination(id, payload);
                if (!mounted) return;
                _load();
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteEvent(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Event'),
            content: const Text('Remove this insemination record? This cannot be undone.'),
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
      await BreedingService.deleteInsemination(id);
      if (!mounted) return;
      _load();
    }
  }

  Widget _tf(TextEditingController c, String label) {
    return TextField(
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
    );
  }

  String _fmtDate(String d) {
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }
}
