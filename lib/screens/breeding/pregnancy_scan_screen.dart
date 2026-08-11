import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import 'package:dfms/widgets/staff_dropdown.dart';
import 'package:dfms/services/lookup_service.dart';
import '../../services/pregnancy_scan_service.dart';

class PregnancyScanScreen extends StatefulWidget {
  const PregnancyScanScreen({super.key});

  @override
  State<PregnancyScanScreen> createState() => _PregnancyScanScreenState();
}

class _PregnancyScanScreenState extends State<PregnancyScanScreen> {
  List<Map<String, dynamic>> _scans = [];
  bool _loading = true;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _purple = Color(0xFF7C3AED);
  static const _bg = Color(0xFFF8FAFC);

  int get _pregnantCount => _scans.where((s) => s['result'] == 'pregnant').length;
  int get _openCount => _scans.where((s) => s['result'] == 'open').length;
  int get _repeatCount => _scans.where((s) => s['result'] == 'repeat').length;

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
    final scans = await PregnancyScanService.getScans(
      cowTag: _searchCtrl.text.trim(),
      result: _filter,
    );
    if (!mounted) return;
    setState(() {
      _scans = scans;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _filtered {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _scans.where((s) {
      final tag = (s['cow_tag'] ?? '').toString().toLowerCase();
      return query.isEmpty || tag.contains(query);
    }).toList();
  }

  _ResultStyle _styleFor(String? result) {
    switch (result) {
      case 'pregnant':
        return _ResultStyle(
          iconColor: const Color(0xFF16A34A),
          bgColor: const Color(0xFFDCFCE7),
          icon: Icons.pregnant_woman,
          chipColor: const Color(0xFF16A34A),
        );
      case 'open':
        return _ResultStyle(
          iconColor: const Color(0xFFDC2626),
          bgColor: const Color(0xFFFEE2E2),
          icon: Icons.cancel_outlined,
          chipColor: const Color(0xFFDC2626),
        );
      case 'repeat':
        return _ResultStyle(
          iconColor: const Color(0xFFD97706),
          bgColor: const Color(0xFFFEF3C7),
          icon: Icons.repeat,
          chipColor: const Color(0xFFD97706),
        );
      default:
        return _ResultStyle(
          iconColor: const Color(0xFF64748B),
          bgColor: const Color(0xFFF1F5F9),
          icon: Icons.help_outline,
          chipColor: const Color(0xFF64748B),
        );
    }
  }

  Future<void> _showRecordDialog() async {
    String cowTag = '';
    String scannerName = '';
    String? lastAiDate;
    bool loadingLastAi = false;
    final gestationCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime scanDate = DateTime.now();
    String result = 'pregnant';
    String method = 'rectal';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text(
              'Record Scan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CowTagAutocomplete(
                      onSelected: (tag) {
                        cowTag = tag;
                        setDialogState(() {
                          loadingLastAi = true;
                          lastAiDate = null;
                        });
                        LookupService.getLastInseminationForCow(tag).then((res) {
                          if (res != null && res['insemination_date'] != null) {
                            final inseminationDate = res['insemination_date'].toString();
                            try {
                              final aiDate = DateTime.parse(inseminationDate);
                              final gestationWeeks =
                                  DateTime.now().difference(aiDate).inDays ~/ 7;
                              setDialogState(() {
                                lastAiDate = inseminationDate;
                                gestationCtrl.text = gestationWeeks.toString();
                                loadingLastAi = false;
                              });
                            } catch (_) {
                              setDialogState(() => loadingLastAi = false);
                            }
                          } else {
                            setDialogState(() => loadingLastAi = false);
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: scanDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                          builder: (context, child) => Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: const ColorScheme.light(
                                primary: _purple,
                              ),
                            ),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          setDialogState(() => scanDate = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: _inputDecoration('Scan Date *'),
                        child: Text(
                          DateFormat('dd MMM yyyy').format(scanDate),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: result,
                      decoration: _inputDecoration('Result *'),
                      items: const [
                        DropdownMenuItem(value: 'pregnant', child: Text('Pregnant')),
                        DropdownMenuItem(value: 'open', child: Text('Open (Not Pregnant)')),
                        DropdownMenuItem(value: 'repeat', child: Text('Repeat Breeding')),
                        DropdownMenuItem(value: 'uncertain', child: Text('Uncertain')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => result = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: method,
                      decoration: _inputDecoration('Method'),
                      items: const [
                        DropdownMenuItem(value: 'rectal', child: Text('Rectal Palpation')),
                        DropdownMenuItem(value: 'ultrasound', child: Text('Ultrasound')),
                        DropdownMenuItem(value: 'blood_test', child: Text('Blood Test')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => method = v);
                      },
                    ),
                    if (result == 'pregnant') ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: gestationCtrl,
                        decoration: _inputDecoration('Gestation Weeks'),
                        keyboardType: TextInputType.number,
                      ),
                      if (loadingLastAi) ...[
                        const SizedBox(height: 6),
                        const Row(
                          children: [
                            SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: _purple,
                              ),
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Looking up last AI date…',
                              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      ] else if (lastAiDate != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDE9FE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.auto_awesome, size: 13, color: _purple),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Auto-calculated from last AI on ${_fmtDate(lastAiDate!)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _purple,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    StaffDropdown(
                      label: 'Scanned By',
                      onChanged: (name) => scannerName = name ?? '',
                      includeNoneOption: true,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: notesCtrl,
                      decoration: _inputDecoration('Notes'),
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _purple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  if (cowTag.isEmpty) return;
                  final payload = <String, dynamic>{
                    'cow_tag': cowTag,
                    'scan_date': DateFormat('yyyy-MM-dd').format(scanDate),
                    'result': result,
                    'method': method,
                    if (gestationCtrl.text.trim().isNotEmpty)
                      'gestation_weeks': int.tryParse(gestationCtrl.text.trim()),
                    if (scannerName.isNotEmpty) 'scanner_name': scannerName,
                    if (notesCtrl.text.trim().isNotEmpty)
                      'notes': notesCtrl.text.trim(),
                  };
                  Navigator.pop(ctx);
                  await PregnancyScanService.addScan(payload);
                  if (!mounted) return;
                  _load();
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> scan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Scan', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'Delete scan record for cow ${scan['cow_tag'] ?? ''}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await PregnancyScanService.deleteScan(scan['id'].toString());
      if (!mounted) return;
      _load();
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  String _fmtDate(String d) {
    try {
      return DateFormat('dd MMM yyyy').format(DateTime.parse(d));
    } catch (_) {
      return d;
    }
  }

  Widget _buildFilterChips() {
    final filters = [
      ('all', 'All'),
      ('pregnant', 'Pregnant'),
      ('open', 'Open'),
      ('repeat', 'Repeat'),
      ('uncertain', 'Uncertain'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: filters.map((f) {
          final selected = _filter == f.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                f.$2,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF475569),
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
              selected: selected,
              onSelected: (_) {
                setState(() => _filter = f.$1);
                _load();
              },
              selectedColor: _purple,
              backgroundColor: Colors.white,
              checkmarkColor: Colors.white,
              side: BorderSide(
                color: selected ? _purple : const Color(0xFFE2E8F0),
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStatsStrip() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statChip('Pregnant: $_pregnantCount', const Color(0xFF16A34A), const Color(0xFFDCFCE7)),
          _statChip('Open: $_openCount', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
          _statChip('Repeat: $_repeatCount', const Color(0xFFD97706), const Color(0xFFFEF3C7)),
        ],
      ),
    );
  }

  Widget _statChip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _buildScanCard(Map<String, dynamic> scan) {
    final result = scan['result'] as String?;
    final style = _styleFor(result);
    final scanDate = scan['scan_date'] as String?;
    final formattedDate = scanDate != null
        ? (() {
            try {
              return DateFormat('dd MMM yyyy').format(DateTime.parse(scanDate));
            } catch (_) {
              return scanDate;
            }
          })()
        : '';
    final gestation = scan['gestation_weeks'];
    final scannerName = scan['scanner_name'] as String?;
    final daysSinceAi = scan['days_since_ai'];
    final method = scan['method'] as String?;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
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
                color: style.bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(style.icon, color: style.iconColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        scan['cow_tag']?.toString() ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: EdgeInsets.zero,
                        onPressed: () => _confirmDelete(scan),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedDate,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _resultChip(PregnancyScanService.resultLabel(result), style.chipColor),
                      _methodChip(PregnancyScanService.methodLabel(method)),
                      if (gestation != null)
                        _infoChip('$gestation weeks gestation', const Color(0xFF7C3AED), const Color(0xFFF3E8FF)),
                      if (daysSinceAi != null)
                        _infoChip('$daysSinceAi days since AI', const Color(0xFF0369A1), const Color(0xFFE0F2FE)),
                    ],
                  ),
                  if (scannerName != null && scannerName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 13, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Text(
                          scannerName,
                          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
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

  Widget _resultChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _methodChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Color(0xFF475569), fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _infoChip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Pregnancy Scanning',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Color(0xFF1E293B),
          ),
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _purple),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showRecordDialog,
        backgroundColor: _purple,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Record Scan', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search by cow tag...',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF94A3B8), size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Color(0xFF94A3B8), size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                  borderSide: const BorderSide(color: _purple, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _buildFilterChips(),
          const SizedBox(height: 10),
          if (!_loading) ...[
            _buildStatsStrip(),
            const SizedBox(height: 10),
          ],
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _purple),
                  )
                : items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 56,
                              color: const Color(0xFF94A3B8).withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No scans found',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Record a scan using the button below',
                              style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 100),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _buildScanCard(items[i]),
                      ),
          ),
        ],
      ),
    );
  }
}

class _ResultStyle {
  final Color iconColor;
  final Color bgColor;
  final IconData icon;
  final Color chipColor;

  const _ResultStyle({
    required this.iconColor,
    required this.bgColor,
    required this.icon,
    required this.chipColor,
  });
}
