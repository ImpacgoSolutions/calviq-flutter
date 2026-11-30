import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/services/lookup_service.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../services/herd_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/animal_picker_scanner.dart';

class DryCowScreen extends StatefulWidget {
  const DryCowScreen({super.key});
  @override
  State<DryCowScreen> createState() => _DryCowScreenState();
}

class _DryCowScreenState extends State<DryCowScreen>
    with SingleTickerProviderStateMixin {
  // Server-side pagination: one controller per tab, 50 cows at a time
  // (sorted by expected_calving_date ASC on the server). The "Calving Soon"
  // tab is filtered by the server (calving_window=soon, 0–14 days). The
  // summary strip comes from the "All" list's `total` / `summary`, i.e. the
  // whole herd, not just the loaded page.
  final _all = PaginatedListController(endpoint: '/herd/dry-cows', includeTotal: true);
  final _soon = PaginatedListController(
      endpoint: '/herd/dry-cows', filters: const {'calving_window': 'soon'});
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _all.addListener(_onListChanged);
    _soon.addListener(_onListChanged);
    _load();
  }

  @override
  void dispose() {
    _all.removeListener(_onListChanged);
    _soon.removeListener(_onListChanged);
    _all.dispose();
    _soon.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 of both tabs (open, pull-to-refresh, after add / delete /
  /// mark calved).
  Future<void> _load() => Future.wait([_all.refresh(), _soon.refresh()]);

  // ── Summary counts ──────────────────────────────────────────────────────────

  int _summaryCount(String key) {
    final v = _all.summary?[key];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  int get _totalDry => _all.total;

  int get _calvinSoonCount => _summaryCount('calving_soon');

  int get _overdueCount => _summaryCount('overdue');

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Dry Cow Management',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: const [],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF059669),
          unselectedLabelColor: context.textSecondary,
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
                _cowList(_all),
                _cowList(_soon),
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
      color: context.surfaceColor,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          _chip('$_totalDry Total Dry', const Color(0xFF059669), const Color(0xFFD1FAE5)),
          const SizedBox(width: 8),
          _chip('$_calvinSoonCount Calving Soon (≤14d)', const Color(0xFFD97706), context.warningBgColor),
          const SizedBox(width: 8),
          _chip('$_overdueCount Overdue', const Color(0xFFDC2626), context.errorBgColor),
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

  Widget _cowList(PaginatedListController list) {
    final items = list.items;
    if (!list.hasStarted || (list.isLoading && items.isEmpty)) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF059669)),
      );
    }
    if (items.isEmpty) {
      return list.hasError ? _buildError(list) : _emptyState();
    }
    return RefreshIndicator(
      color: const Color(0xFF059669),
      onRefresh: _load,
      child: NotificationListener<ScrollNotification>(
        onNotification: list.onScroll,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length + (list.hasNext || list.hasError ? 1 : 0),
          itemBuilder: (_, i) => i < items.length
              ? _card(items[i])
              : _buildListFooter(list),
        ),
      ),
    );
  }

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter(PaginatedListController list) {
    if (list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF059669)),
            label: const Text('Failed to load', style: TextStyle(color: Color(0xFF059669))),
          ),
        ),
      );
    }
    // Trigger the next page if the list is shorter than the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => list.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF059669))),
      ),
    );
  }

  Widget _buildError(PaginatedListController list) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('Failed to load', style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: list.retry, child: const Text('Retry')),
        ]),
      );

  // ── Card ────────────────────────────────────────────────────────────────────

  Widget _card(Map<String, dynamic> item) {
    final _rawDays = item['days_until_calving'];
    final int? days = _rawDays == null ? null : (_rawDays is int ? _rawDays : int.tryParse(_rawDays.toString()));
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
      iconBg = context.errorBgColor;
      iconColor = const Color(0xFFDC2626);
      iconData = Icons.warning_amber_rounded;
    } else if (soon) {
      iconBg = context.amberBgColor;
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
      final abs = days.abs();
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
        side: BorderSide(color: context.borderColor),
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
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (item['dry_off_date'] != null)
                    Text(
                      'Dried: ${_fmtDate(item['dry_off_date'])}',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                    ),
                  if (item['expected_calving_date'] != null)
                    Text(
                      'Expected: ${_fmtDate(item['expected_calving_date'])}',
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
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
    String recordedBy = '';
    final notesCtrl = TextEditingController();

    final now = DateTime.now();
    DateTime dryOffDate = now;
    DateTime expectedCalvingDate = now.add(const Duration(days: 63));
    String? autoCalcLabel;
    bool estimateBusy = false;
    String? estimateNote;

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
        builder: (ctx, setSt) {
          Future<void> runEstimate() async {
            if (cowTag.trim().isEmpty) return;
            setSt(() { estimateBusy = true; estimateNote = null; });
            try {
              final est = await HerdService.estimateDryCow(cowTag.trim());
              if (est.isEmpty || est['dry_off_date'] == null) {
                setSt(() { estimateBusy = false; estimateNote = 'No data found for this cow.'; });
                return;
              }
              final parsedDryOff = DateTime.tryParse(est['dry_off_date'].toString());
              final parsedCalving = DateTime.tryParse(est['expected_calving_date'].toString());
              final conf = est['confidence']?.toString() ?? 'low';
              final confLabel = conf == 'high' ? '● High confidence' : conf == 'medium' ? '◑ Medium confidence' : '○ Low confidence';
              setSt(() {
                estimateBusy = false;
                if (parsedDryOff != null) {
                  dryOffDate = parsedDryOff;
                  dryOffCtrl.text = DateFormat('dd MMM yyyy').format(parsedDryOff);
                }
                if (parsedCalving != null) {
                  expectedCalvingDate = parsedCalving;
                  calvingCtrl.text = DateFormat('dd MMM yyyy').format(parsedCalving);
                }
                autoCalcLabel = null;
                estimateNote = '$confLabel — ${est['reason'] ?? ''}';
              });
            } catch (_) {
              setSt(() { estimateBusy = false; estimateNote = 'Estimate failed. Please enter dates manually.'; });
            }
          }

          return AlertDialog(
          title: Text(
            'Record Dry-Off',
            style: TextStyle(fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CowTagAutocomplete(
                  onSelected: (tag) {
                    cowTag = tag;
                    setSt(() { estimateNote = null; });
                    autoFillCalvingDate(tag, setSt);
                  },
                  onQrScan: () async {
                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                    if (result != null) {
                      final tag = result['tag_number']?.toString() ?? '';
                      setSt(() { cowTag = tag; });
                      return tag;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0D9488), Color(0xFF059669)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: estimateBusy ? null : runEstimate,
                      icon: estimateBusy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.auto_awesome, size: 16),
                      label: Text(estimateBusy ? 'Estimating…' : 'Auto Estimate Dry-Off · AI',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ),
                ),
                if (estimateNote != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: estimateNote!.startsWith('No') || estimateNote!.startsWith('Estimate')
                          ? const Color(0xFFFEF2F2)
                          : const Color(0xFF0D9488).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: estimateNote!.startsWith('No') || estimateNote!.startsWith('Estimate')
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFF0D9488).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          estimateNote!.startsWith('No') || estimateNote!.startsWith('Estimate')
                              ? Icons.info_outline
                              : Icons.auto_awesome,
                          size: 13,
                          color: estimateNote!.startsWith('No') || estimateNote!.startsWith('Estimate')
                              ? const Color(0xFFEF4444)
                              : const Color(0xFF0D9488),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            estimateNote!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: estimateNote!.startsWith('No') || estimateNote!.startsWith('Estimate')
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFF0D9488),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                StaffDropdown(
                  label: 'Recorded By',
                  onChanged: (name) => recordedBy = name,
                  includeNoneOption: true,
                ),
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
                  if (recordedBy.trim().isNotEmpty) 'recorded_by': recordedBy.trim(),
                  if (notesCtrl.text.trim().isNotEmpty)
                    'notes': notesCtrl.text.trim(),
                });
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
            style: TextStyle(fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Select the actual calving date:',
                style: TextStyle(fontSize: 13, color: context.textSecondary),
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
    return const EmptyStateWidget(
      icon: Icons.water_drop_outlined,
      title: 'No Dry Cows',
      subtitle: 'Cows currently in their dry period will be listed here.',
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
