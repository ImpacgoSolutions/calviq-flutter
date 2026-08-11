import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dfms/widgets/cow_tag_autocomplete.dart';
import 'package:dfms/services/lookup_service.dart';
import '../../services/herd_service.dart';

class DryCowScreen extends StatefulWidget {
  const DryCowScreen({super.key});
  @override
  State<DryCowScreen> createState() => _DryCowScreenState();
}

class _DryCowScreenState extends State<DryCowScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _dryCows = [];
  bool _loading = true;
  late TabController _tabController;

  List<Map<String, dynamic>> get _calvingSoon =>
      _dryCows.where((c) {
        final days = c['days_until_calving'];
        if (days == null) return false;
        final d = days as int;
        return d >= 0 && d <= 14;
      }).toList();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await HerdService.getDryCows();
    if (!mounted) return;
    setState(() {
      _dryCows = data;
      _loading = false;
    });
  }

  // ── Summary counts ──────────────────────────────────────────────────────────

  int get _totalDry => _dryCows.length;

  int get _calvinSoonCount {
    return _dryCows.where((c) {
      final days = c['days_until_calving'];
      if (days == null) return false;
      final d = days as int;
      return d >= 0 && d <= 14;
    }).length;
  }

  int get _overdueCount {
    return _dryCows.where((c) {
      final days = c['days_until_calving'];
      if (days == null) return false;
      return (days as int) < 0;
    }).length;
  }

  // ── Build ───────────────────────────────────────────────────────────────────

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
          'Dry Cow Management',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF059669)),
            onPressed: _load,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF059669),
          unselectedLabelColor: const Color(0xFF64748B),
          indicatorColor: const Color(0xFF059669),
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Dry Cows'),
            Tab(text: 'Calving Soon'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: const Color(0xFF059669),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Record Dry-Off',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          _summaryStrip(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _cowList(_dryCows),
                _cowList(_calvingSoon),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Summary strip ───────────────────────────────────────────────────────────

  Widget _summaryStrip() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          _chip('$_totalDry Total Dry', const Color(0xFF059669), const Color(0xFFD1FAE5)),
          const SizedBox(width: 8),
          _chip('$_calvinSoonCount Calving Soon (≤14d)', const Color(0xFFD97706), const Color(0xFFFEF3C7)),
          const SizedBox(width: 8),
          _chip('$_overdueCount Overdue', const Color(0xFFDC2626), const Color(0xFFFEE2E2)),
        ],
      ),
    );
  }

  Widget _chip(String label, Color textColor, Color bgColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  // ── List view ───────────────────────────────────────────────────────────────

  Widget _cowList(List<Map<String, dynamic>> items) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF059669)),
      );
    }
    if (items.isEmpty) {
      return _emptyState();
    }
    return RefreshIndicator(
      color: const Color(0xFF059669),
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: items.length,
        itemBuilder: (_, i) => _card(items[i]),
      ),
    );
  }

  // ── Card ────────────────────────────────────────────────────────────────────

  Widget _card(Map<String, dynamic> item) {
    final days = item['days_until_calving'] as int?;
    final bool overdue = days != null && days < 0;
    final bool urgent = days != null && days >= 0 && days <= 7;
    final bool soon = days != null && days >= 0 && days <= 14;

    // Icon container color-coding
    Color iconBg;
    Color iconColor;
    IconData iconData;

    if (overdue) {
      iconBg = const Color(0xFF7F1D1D);
      iconColor = Colors.white;
      iconData = Icons.error;
    } else if (urgent) {
      iconBg = const Color(0xFFFEE2E2);
      iconColor = const Color(0xFFDC2626);
      iconData = Icons.warning_amber_rounded;
    } else if (soon) {
      iconBg = const Color(0xFFFFF7ED);
      iconColor = const Color(0xFFEA580C);
      iconData = Icons.schedule;
    } else {
      iconBg = const Color(0xFFD1FAE5);
      iconColor = const Color(0xFF059669);
      iconData = Icons.grass;
    }

    // Days indicator text + style
    String daysLabel;
    Color daysColor;
    bool daysBold = false;

    if (overdue) {
      final abs = days!.abs();
      daysLabel = 'OVERDUE $abs day${abs == 1 ? '' : 's'}';
      daysColor = const Color(0xFFDC2626);
      daysBold = true;
    } else if (days == null) {
      daysLabel = 'Unknown';
      daysColor = const Color(0xFF94A3B8);
    } else if (urgent) {
      daysLabel = 'In $days day${days == 1 ? '' : 's'}';
      daysColor = const Color(0xFFDC2626);
    } else if (soon) {
      daysLabel = 'In $days days';
      daysColor = const Color(0xFFEA580C);
    } else {
      daysLabel = 'In $days days';
      daysColor = const Color(0xFF059669);
    }

    final tag = item['cow_tag']?.toString() ?? item['tag']?.toString() ?? '—';
    final id = item['id']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Icon container
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(iconData, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            // Main info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (item['dry_off_date'] != null)
                    Text(
                      'Dried: ${_fmtDate(item['dry_off_date'])}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  if (item['expected_calving_date'] != null)
                    Text(
                      'Expected: ${_fmtDate(item['expected_calving_date'])}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    daysLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: daysBold ? FontWeight.w800 : FontWeight.w600,
                      color: daysColor,
                    ),
                  ),
                ],
              ),
            ),
            // Action buttons
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => _showCalvedDialog(item),
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFD1FAE5),
                    foregroundColor: const Color(0xFF059669),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text(
                    'Mark Calved',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 6),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => _deleteConfirm(id, tag),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Add dry-off dialog ──────────────────────────────────────────────────────

  void _showAddDialog() {
    String cowTag = '';
    final notesCtrl = TextEditingController();

    final now = DateTime.now();
    DateTime dryOffDate = now;
    DateTime expectedCalvingDate = now.add(const Duration(days: 63));
    String? autoCalcLabel;

    final dryOffCtrl =
        TextEditingController(text: DateFormat('dd MMM yyyy').format(dryOffDate));
    final calvingCtrl = TextEditingController(
        text: DateFormat('dd MMM yyyy').format(expectedCalvingDate));

    Future<void> autoFillCalvingDate(
        String tag, void Function(void Function()) setSt) async {
      if (tag.isEmpty) return;
      final result = await LookupService.getLastInseminationForCow(tag);
      if (result == null) return;
      final rawDate = result['insemination_date'];
      if (rawDate == null) return;
      final insemDate = DateTime.tryParse(rawDate.toString());
      if (insemDate == null) return;
      final calcCalving = insemDate.add(const Duration(days: 283));
      setSt(() {
        expectedCalvingDate = calcCalving;
        calvingCtrl.text = DateFormat('dd MMM yyyy').format(calcCalving);
        autoCalcLabel =
            'Auto-calculated from AI on ${DateFormat('dd MMM yyyy').format(insemDate)}';
      });
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text(
            'Record Dry-Off',
            style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CowTagAutocomplete(
                  onSelected: (tag) {
                    cowTag = tag;
                    autoFillCalvingDate(tag, setSt);
                  },
                ),
                const SizedBox(height: 12),
                // Dry-off date picker
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: dryOffDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                      builder: (c, child) => Theme(
                        data: Theme.of(c).copyWith(
                          colorScheme: const ColorScheme.light(primary: Color(0xFF059669)),
                        ),
                        child: child!,
                      ),
                    );
                    if (p != null) {
                      setSt(() {
                        dryOffDate = p;
                        dryOffCtrl.text = DateFormat('dd MMM yyyy').format(p);
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: _tf(dryOffCtrl, 'Dry-Off Date*',
                        suffix: const Icon(Icons.calendar_today_outlined, size: 18,
                            color: Color(0xFF64748B))),
                  ),
                ),
                const SizedBox(height: 12),
                // Expected calving date picker
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: expectedCalvingDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      builder: (c, child) => Theme(
                        data: Theme.of(c).copyWith(
                          colorScheme: const ColorScheme.light(primary: Color(0xFF059669)),
                        ),
                        child: child!,
                      ),
                    );
                    if (p != null) {
                      setSt(() {
                        expectedCalvingDate = p;
                        calvingCtrl.text = DateFormat('dd MMM yyyy').format(p);
                        autoCalcLabel = null;
                      });
                    }
                  },
                  child: IgnorePointer(
                    child: _tf(calvingCtrl, 'Expected Calving Date*',
                        suffix: const Icon(Icons.calendar_today_outlined, size: 18,
                            color: Color(0xFF64748B))),
                  ),
                ),
                if (autoCalcLabel != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF0D9488).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome,
                            size: 13, color: Color(0xFF0D9488)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            autoCalcLabel!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _tf(notesCtrl, 'Notes (optional)', maxLines: 3),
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
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (cowTag.trim().isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Cow tag is required')),
                  );
                  return;
                }
                Navigator.pop(ctx);
                await HerdService.addDryCow({
                  'cow_tag': cowTag.trim(),
                  'dry_off_date': DateFormat('yyyy-MM-dd').format(dryOffDate),
                  'expected_calving_date':
                      DateFormat('yyyy-MM-dd').format(expectedCalvingDate),
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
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

  // ── Mark as Calved dialog ───────────────────────────────────────────────────

  void _showCalvedDialog(Map<String, dynamic> item) {
    final tag = item['cow_tag']?.toString() ?? item['tag']?.toString() ?? '—';
    final id = item['id']?.toString() ?? '';

    DateTime calvingDate = DateTime.now();
    final calvingCtrl =
        TextEditingController(text: DateFormat('dd MMM yyyy').format(calvingDate));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: Text(
            'Mark $tag as calved?',
            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select the actual calving date:',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: ctx,
                    initialDate: calvingDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                    builder: (c, child) => Theme(
                      data: Theme.of(c).copyWith(
                        colorScheme: const ColorScheme.light(primary: Color(0xFF059669)),
                      ),
                      child: child!,
                    ),
                  );
                  if (p != null) {
                    setSt(() {
                      calvingDate = p;
                      calvingCtrl.text = DateFormat('dd MMM yyyy').format(p);
                    });
                  }
                },
                child: IgnorePointer(
                  child: _tf(calvingCtrl, 'Actual Calving Date',
                      suffix: const Icon(Icons.calendar_today_outlined, size: 18,
                          color: Color(0xFF64748B))),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                await HerdService.markCalved(
                  id,
                  DateFormat('yyyy-MM-dd').format(calvingDate),
                );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Calving recorded. Post-calving health check task created automatically.',
                    ),
                    backgroundColor: Color(0xFF059669),
                  ),
                );
                _load();
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Delete confirmation ─────────────────────────────────────────────────────

  Future<void> _deleteConfirm(String id, String tag) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Remove Dry Cow'),
            content: Text('Remove $tag from the dry cow list? This cannot be undone.'),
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

    if (ok) {
      await HerdService.deleteDryCow(id);
      if (!mounted) return;
      _load();
    }
  }

  // ── Empty state ─────────────────────────────────────────────────────────────

  Widget _emptyState() {
    final isCalvingTab = _tabController.index == 1;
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
                color: const Color(0xFFD1FAE5),
                borderRadius: BorderRadius.circular(40),
              ),
              child: const Icon(Icons.grass, size: 40, color: Color(0xFF059669)),
            ),
            const SizedBox(height: 20),
            Text(
              isCalvingTab ? 'No Cows Calving Soon' : 'No Dry Cows',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isCalvingTab
                  ? 'No cows are expected to calve within the next 14 days.'
                  : 'Tap "Record Dry-Off" to add a cow to the dry period.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  Widget _tf(
    TextEditingController c,
    String label, {
    int maxLines = 1,
    Widget? suffix,
  }) {
    return TextField(
      controller: c,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        suffixIcon: suffix,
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
