import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/widgets/ocr_dialog_button.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import '../../services/breeding_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class InseminationLogScreen extends StatefulWidget {
  const InseminationLogScreen({super.key});

  @override
  State<InseminationLogScreen> createState() => _InseminationLogScreenState();
}

class _InseminationLogScreenState extends State<InseminationLogScreen> {
  // Server-side pagination: records are loaded 50 at a time as the user
  // scrolls; the outcome filter and the cow-tag search are applied by the server.
  final _list = PaginatedListController(endpoint: '/insemination');
  Timer? _searchDebounce;
  String _filter = 'all';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _list.addListener(_onListChanged);
    _searchCtrl.addListener(_onSearchChanged);
    _list.setFilters(_serverFilters()); // first page
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _list.removeListener(_onListChanged);
    _list.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 keeping the current filter/search (pull-to-refresh and
  /// after add / update / delete).
  Future<void> _load() => _list.refresh();

  // `outcome` (legacy exact filter, as BreedingService.getInseminations sent)
  // and `cow_tag` (server: case-insensitive contains — same as the old
  // client-side tag search).
  Map<String, String?> _serverFilters() => {
        'outcome': _filter == 'all' ? null : _filter,
        'cow_tag': _searchCtrl.text.trim(),
      };

  void _applyFilters() => _list.setFilters(_serverFilters());

  String _lastSearch = '';
  void _onSearchChanged() {
    final q = _searchCtrl.text.trim();
    setState(() {}); // clear-icon visibility
    if (q == _lastSearch) return;
    _lastSearch = q;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), _applyFilters);
  }

  // Search + filter now happen on the server (applied before paging).
  List<Map<String, dynamic>> get _filtered => _list.items;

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
          'breeding_insemination'.tr(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
        centerTitle: true,
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddEventDialog,
        backgroundColor: const Color(0xFF7C3AED),
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          'common_record'.tr(),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          _buildFiltersAndSearch(),
          Expanded(
            child: !_list.hasStarted || (_list.isLoading && _filtered.isEmpty)
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF7C3AED),
                    ),
                  )
                : _filtered.isEmpty
                    ? (_list.hasError ? _buildError() : _emptyState())
                    : RefreshIndicator(
                        color: const Color(0xFF7C3AED),
                        onRefresh: _load,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _filtered.length + (_list.hasNext || _list.hasError ? 1 : 0),
                            itemBuilder: (_, i) => i < _filtered.length
                                ? _eventCard(_filtered[i])
                                : _buildListFooter(),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  // ─── Pagination footer / error ──────────────────────────────────────────────

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildListFooter() {
    if (_list.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: TextButton.icon(
            onPressed: _list.retry,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF7C3AED)),
            label: Text('common_failed'.tr(), style: const TextStyle(color: Color(0xFF7C3AED))),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF7C3AED))),
      ),
    );
  }

  Widget _buildError() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 40, color: Color(0xFF94A3B8)),
          const SizedBox(height: 8),
          Text('common_failed'.tr(), style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 8),
          TextButton(onPressed: _list.retry, child: const Text('Retry')),
        ]),
      );

  Widget _buildFiltersAndSearch() {
    final filters = [
      ('all', 'cow_list_filter_all'.tr()),
      ('pending', 'dashboard_active'.tr()),
      ('confirmed_pregnant', 'herd_pregnant'.tr()),
      ('not_pregnant', 'herd_open'.tr()),
    ];

    return Container(
      color: context.cardColor,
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
                        color: selected ? Colors.white : context.textSecondary,
                      ),
                    ),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _filter = f.$1);
                      _applyFilters(); // resets to page 1 on the server
                    },
                    selectedColor: const Color(0xFF7C3AED),
                    backgroundColor: context.neutralBgColor,
                    checkmarkColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? const Color(0xFF7C3AED) : context.borderColor,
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
                hintText: 'health_search_hint'.tr(),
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
                fillColor: context.inputFillColor,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.borderColor),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: context.borderColor),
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
    final bullSemen = event['bull_ref']?.toString();
    final technician = event['technician_name']?.toString();
    final id = event['id']?.toString() ?? '';

    Color iconColor;
    Color iconBg;
    IconData iconData;

    switch (outcome) {
      case 'confirmed_pregnant':
        iconColor = const Color(0xFF16A34A);
        iconBg = context.successBorderColor;
        iconData = Icons.check_circle_outline;
        break;
      case 'not_pregnant':
        iconColor = const Color(0xFFDC2626);
        iconBg = context.errorBgColor;
        iconData = Icons.cancel_outlined;
        break;
      default:
        iconColor = const Color(0xFFD97706);
        iconBg = context.warningBgColor;
        iconData = Icons.schedule;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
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
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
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
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _methodChip(method),
                      if (bullSemen != null && bullSemen.isNotEmpty)
                        _infoChip(Icons.male, bullSemen, const Color(0xFF7C3AED), context.purpleBgColor),
                      if (technician != null && technician.isNotEmpty)
                        _infoChip(Icons.person_outline, technician, const Color(0xFF2563EB), context.infoBgColor),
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
                  tooltip: 'common_update'.tr(),
                ),
                const SizedBox(height: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                  onPressed: () => _deleteEvent(id),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'common_delete'.tr(),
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
        bg = context.successBorderColor;
        break;
      case 'not_pregnant':
        color = const Color(0xFFDC2626);
        bg = context.errorBgColor;
        break;
      default:
        color = const Color(0xFFD97706);
        bg = context.warningBgColor;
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
        color: isNatural ? context.mintBgColor : context.infoBgColor,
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
    return const EmptyStateWidget(
      icon: Icons.science_outlined,
      title: 'No Insemination Records',
      subtitle: 'AI and natural service breeding records will be logged here.',
    );
  }

  void _showAddEventDialog() {
    String cowTag = '';
    String? ocrCowTag;   // pre-fill for CowTagAutocomplete via initialValue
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
          title: Text(
            'breeding_insemination'.tr(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OcrDialogButton(
                  type: 'insemination',
                  color: const Color(0xFF7C3AED),
                  onExtracted: (f) => setSt(() {
                    if (f['cow_tag'] != null) {
                      ocrCowTag = f['cow_tag'];
                      cowTag    = f['cow_tag']!;
                    }
                    if (f['bull_semen'] != null) bullSemenCtrl.text = f['bull_semen']!;
                    if (f['technician'] != null) technician = f['technician']!;
                    if (f['insemination_date'] != null) {
                      try {
                        final d = DateFormat('dd/MM/yyyy').parseStrict(f['insemination_date']!);
                        dateValue = DateFormat('yyyy-MM-dd').format(d);
                        dateCtrl.text = f['insemination_date']!;
                      } catch (_) {}
                    }
                  }),
                ),
                const SizedBox(height: 10),
                CowTagAutocomplete(
                  key: ValueKey(ocrCowTag ?? ''),
                  initialValue: ocrCowTag,
                  onSelected: (tag) => setSt(() { cowTag = tag; ocrCowTag = tag; }),
                  onQrScan: () async {
                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()),
                    );
                    if (result != null) {
                      final tag = result['tag_number']?.toString() ?? '';
                      setSt(() { cowTag = tag; ocrCowTag = tag; });
                      return tag;
                    }
                    return null;
                  },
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
                        labelText: 'health_date'.tr(),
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
                  decoration: InputDecoration(
                    labelText: 'breeding_insemination'.tr(),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem(value: 'ai', child: Text('breeding_insemination'.tr())),
                    DropdownMenuItem(value: 'natural', child: Text('breeding_bull_management'.tr())),
                  ],
                  onChanged: (v) => setSt(() => method = v ?? 'ai'),
                ),
                const SizedBox(height: 10),
                _tf(bullSemenCtrl, 'Bull / Semen (optional)'),
                const SizedBox(height: 10),
                StaffDropdown(
                  label: 'health_vet_by'.tr(),
                  onChanged: (name) => technician = name,
                  includeNoneOption: true,
                ),
                const SizedBox(height: 10),
                _tf(notesCtrl, 'health_notes'.tr()),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('common_cancel'.tr()),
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
                  'bull_ref': bullSemenCtrl.text.trim().isEmpty ? null : bullSemenCtrl.text.trim(),
                  'technician_name': technician.isEmpty ? null : technician,
                  'notes': notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  'outcome': 'pending',
                });
                if (!mounted) return;
                // Auto-calculate expected calving date (gestation ≈ 280 days)
                String calvingMsg = '';
                try {
                  final insemDt = DateTime.parse(dateValue);
                  final calvingDt = insemDt.add(const Duration(days: 280));
                  calvingMsg = '  •  Expected calving: ${DateFormat('dd MMM yyyy').format(calvingDt)}';
                } catch (_) {}
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text('Insemination saved.$calvingMsg'),
                  backgroundColor: const Color(0xFF16A34A),
                  duration: Duration(seconds: calvingMsg.isEmpty ? 2 : 6),
                ));
                _load();
              },
              child: Text('common_save'.tr()),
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
          title: Text(
            'common_update'.tr(),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: outcome,
                  decoration: InputDecoration(
                    labelText: 'breeding_reproduction'.tr(),
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  items: [
                    DropdownMenuItem(value: 'pending', child: Text('dashboard_active'.tr())),
                    DropdownMenuItem(value: 'confirmed_pregnant', child: Text('herd_pregnant'.tr())),
                    DropdownMenuItem(value: 'not_pregnant', child: Text('herd_open'.tr())),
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
                        labelText: 'breeding_pregnancy_scan'.tr(),
                        border: const OutlineInputBorder(),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18, color: Colors.grey.shade500),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _tf(notesCtrl, 'health_notes'.tr()),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('common_cancel'.tr()),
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
              child: Text('common_update'.tr()),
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
            title: Text('common_delete'.tr()),
            content: Text('Remove this insemination record? This cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('common_cancel'.tr()),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text('common_delete'.tr(), style: const TextStyle(color: Color(0xFFDC2626))),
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
