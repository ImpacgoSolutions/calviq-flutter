import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import 'package:dfms/widgets/staff_dropdown.dart';
import '../../services/heat_detection_service.dart';

class HeatDetectionScreen extends StatefulWidget {
  const HeatDetectionScreen({super.key});

  @override
  State<HeatDetectionScreen> createState() => _HeatDetectionScreenState();
}

class _HeatDetectionScreenState extends State<HeatDetectionScreen> {
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _pink = Color(0xFFDB2777);
  static const _pinkBg = Color(0xFFFCE7F3);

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
    final data = await HeatDetectionService.getHeatEvents(
      cowTag: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
      action: _filter == 'all' ? null : _filter,
    );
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

  String _signLabel(String s) {
    const labels = {
      'standing_heat': 'Standing Heat',
      'mounting': 'Mounting',
      'discharge': 'Discharge',
      'restlessness': 'Restlessness',
      'bellowing': 'Bellowing',
      'swollen_vulva': 'Swollen Vulva',
    };
    return labels[s] ?? s;
  }

  String _fmtDate(String d) {
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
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
          'Heat Detection Log',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _pink),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddEventDialog,
        backgroundColor: _pink,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Record Heat',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          _buildFiltersAndSearch(),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _pink),
                  )
                : _filtered.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        color: _pink,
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
      ('none', 'Observed'),
      ('inseminated', 'Inseminated'),
      ('scheduled_ai', 'AI Scheduled'),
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
                    selectedColor: _pink,
                    backgroundColor: const Color(0xFFF1F5F9),
                    checkmarkColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? _pink : const Color(0xFFE2E8F0),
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
                  borderSide: const BorderSide(color: _pink),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventCard(Map<String, dynamic> event) {
    final cowTag = event['cow_tag']?.toString() ?? '?';
    final eventDate = event['event_date']?.toString() ?? event['date']?.toString();
    final intensity = event['intensity']?.toString() ?? 'moderate';
    final action = event['action']?.toString() ?? 'none';
    final observedBy = event['observed_by']?.toString();
    final id = event['id']?.toString() ?? '';
    final signs = (event['heat_signs'] as String? ?? '')
        .split(',')
        .where((s) => s.isNotEmpty)
        .toList();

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
                color: _pinkBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.favorite, color: _pink, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cow: $cowTag',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  if (eventDate != null && eventDate.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      _fmtDate(eventDate),
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                  if (signs.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: signs.map((s) => _signChip(s)).toList(),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _intensityChip(intensity),
                      _actionChip(action),
                      if (observedBy != null && observedBy.isNotEmpty)
                        _infoChip(
                          Icons.person_outline,
                          observedBy,
                          const Color(0xFF2563EB),
                          const Color(0xFFDBEAFE),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
              onPressed: () => _deleteEvent(id),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              tooltip: 'Delete',
            ),
          ],
        ),
      ),
    );
  }

  Widget _signChip(String sign) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _pinkBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _signLabel(sign),
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: _pink,
        ),
      ),
    );
  }

  Widget _intensityChip(String intensity) {
    Color color;
    Color bg;
    switch (intensity) {
      case 'mild':
        color = const Color(0xFF16A34A);
        bg = const Color(0xFFDCFCE7);
        break;
      case 'strong':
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
        HeatDetectionService.intensityLabel(intensity),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      ),
    );
  }

  Widget _actionChip(String action) {
    Color color;
    Color bg;
    switch (action) {
      case 'inseminated':
        color = const Color(0xFF16A34A);
        bg = const Color(0xFFDCFCE7);
        break;
      case 'scheduled_ai':
        color = const Color(0xFF2563EB);
        bg = const Color(0xFFDBEAFE);
        break;
      default:
        color = const Color(0xFF64748B);
        bg = const Color(0xFFF1F5F9);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(
        HeatDetectionService.actionLabel(action),
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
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
                color: _pinkBg,
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.favorite_border, size: 40, color: _pink),
            ),
            const SizedBox(height: 20),
            const Text(
              'No heat events recorded',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap + to record a heat observation.',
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
    String observedBy = '';
    final notesCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
      text: DateFormat('dd/MM/yyyy').format(DateTime.now()),
    );
    String dateValue = DateFormat('yyyy-MM-dd').format(DateTime.now());
    String intensity = 'moderate';
    String action = 'none';
    List<String> selectedSigns = [];

    const allSigns = [
      ('standing_heat', 'Standing Heat'),
      ('mounting', 'Mounting'),
      ('discharge', 'Discharge'),
      ('restlessness', 'Restlessness'),
      ('bellowing', 'Bellowing'),
      ('swollen_vulva', 'Swollen Vulva'),
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text(
            'Record Heat Event',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1E293B),
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        suffixIcon: Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: intensity,
                  decoration: const InputDecoration(
                    labelText: 'Intensity',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'mild', child: Text('Mild')),
                    DropdownMenuItem(value: 'moderate', child: Text('Moderate')),
                    DropdownMenuItem(value: 'strong', child: Text('Strong')),
                  ],
                  onChanged: (v) {
                    setSt(() {
                      intensity = v ?? 'moderate';
                      if (intensity == 'strong' && action == 'none') {
                        action = 'scheduled_ai';
                      }
                    });
                  },
                ),
                if (intensity == 'strong' && action == 'scheduled_ai') ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, size: 14, color: Color(0xFF2563EB)),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Strong heat detected — AI recommended today',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF2563EB),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Heat Signs',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                ...allSigns.map((sign) {
                  final checked = selectedSigns.contains(sign.$1);
                  return CheckboxListTile(
                    value: checked,
                    onChanged: (val) {
                      setSt(() {
                        if (val == true) {
                          selectedSigns.add(sign.$1);
                        } else {
                          selectedSigns.remove(sign.$1);
                        }
                      });
                    },
                    title: Text(
                      sign.$2,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
                    ),
                    activeColor: _pink,
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                  );
                }),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: action,
                  decoration: const InputDecoration(
                    labelText: 'Action Taken',
                    border: OutlineInputBorder(),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Observed Only')),
                    DropdownMenuItem(value: 'inseminated', child: Text('Inseminated')),
                    DropdownMenuItem(value: 'scheduled_ai', child: Text('AI Scheduled')),
                  ],
                  onChanged: (v) => setSt(() => action = v ?? 'none'),
                ),
                const SizedBox(height: 10),
                StaffDropdown(
                  label: 'Observed By',
                  onChanged: (name) => observedBy = name ?? '',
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
                backgroundColor: _pink,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (cowTag.isEmpty) return;
                Navigator.pop(ctx);
                await HeatDetectionService.addHeatEvent({
                  'cow_tag': cowTag,
                  'event_date': dateValue,
                  'intensity': intensity,
                  'heat_signs': selectedSigns.join(','),
                  'action': action,
                  'observed_by': observedBy.isEmpty ? null : observedBy,
                  'notes': notesCtrl.text.trim().isEmpty
                      ? null
                      : notesCtrl.text.trim(),
                });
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

  Future<void> _deleteEvent(String id) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Heat Event'),
            content: const Text(
              'Remove this heat detection record? This cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Color(0xFFDC2626)),
                ),
              ),
            ],
          ),
        ) ??
        false;
    if (ok) {
      await HeatDetectionService.deleteHeatEvent(id);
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
}
