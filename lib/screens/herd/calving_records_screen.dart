import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import '../../services/calving_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../services/auth/api_client.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class CalvingRecordsScreen extends StatefulWidget {
  const CalvingRecordsScreen({super.key});

  @override
  State<CalvingRecordsScreen> createState() => _CalvingRecordsScreenState();
}

class _CalvingRecordsScreenState extends State<CalvingRecordsScreen> {
  // Server-side pagination: calving records load 50 at a time as the user
  // scrolls; the cow-tag search is applied by the server (legacy `cow_tag`
  // contains-match, same param CalvingService.getCalvings sends) and the
  // summary tiles come from `total` / `summary` over all matching rows.
  final _list = PaginatedListController(endpoint: '/calving-records', includeTotal: true);
  final _searchCtrl = TextEditingController();

  static const _teal = Color(0xFF059669);
  Color get _tealBg => context.successBorderColor;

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
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onListChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads page 1 with the current search (open, pull-to-refresh, after
  /// add / delete).
  Future<void> _load() {
    final tag = _searchCtrl.text.trim();
    // Same search → explicit refresh; otherwise setFilters resets to page 1.
    if (_list.hasStarted && (_list.filters['cow_tag'] ?? '') == tag) {
      return _list.refresh();
    }
    return _list.setFilters({'cow_tag': tag});
  }

  int _summaryCount(String key) {
    final v = _list.summary?[key];
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  bool get _loading => !_list.hasStarted || (_list.isLoading && _list.items.isEmpty);

  int get _totalCalvings => _list.total;

  int get _thisMonth => _summaryCount('this_month');

  int get _aliveThisMonth => _summaryCount('alive_this_month');

  /// Exact number of previous calvings for [tag] (server count, not the
  /// loaded page) — used for the suggested calf tag.
  Future<int> _previousCalvingCount(String tag) async {
    try {
      final r = await ApiClient.getRaw(
          '/calving-records?limit=1&include_total=true&cow_tag_exact=${Uri.encodeQueryComponent(tag)}');
      final p = r is Map ? r['pagination'] : null;
      final t = p is Map ? p['total_records'] : null;
      if (t is num) return t.toInt();
      return int.tryParse(t?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.cardColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'breeding_calving_records'.tr(),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary),
        ),
        centerTitle: true,
        actions: const [],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        backgroundColor: _teal,
        icon: const Icon(Icons.add, color: Colors.white),
        label: Text(
          'breeding_calving_records'.tr(),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: context.cardColor,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'health_search_hint'.tr(),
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
                fillColor: context.inputFillColor,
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
              color: context.cardColor,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  _statBox('Total', _totalCalvings.toString(), const Color(0xFF0EA5E9), context.skyBgColor),
                  const SizedBox(width: 10),
                  _statBox('This Month', _thisMonth.toString(), _teal, _tealBg),
                  const SizedBox(width: 10),
                  _statBox('Alive This Month', _aliveThisMonth.toString(), const Color(0xFF16A34A), context.successBorderColor),
                ],
              ),
            ),
          // List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _teal))
                : _list.items.isEmpty
                    ? (_list.hasError ? _buildError() : _emptyState())
                    : RefreshIndicator(
                        color: _teal,
                        onRefresh: _load,
                        child: NotificationListener<ScrollNotification>(
                          onNotification: _list.onScroll,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _list.items.length + (_list.hasNext || _list.hasError ? 1 : 0),
                            itemBuilder: (_, i) => i < _list.items.length
                                ? _card(_list.items[i])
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
            icon: const Icon(Icons.refresh, size: 18, color: _teal),
            label: Text('common_failed'.tr(), style: const TextStyle(color: _teal)),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _teal)),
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
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: context.textSecondary),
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
    final birthWeight = item['birth_weight_kg'];
    final calfAlive = item['calf_alive'] == true;
    final colostrumGiven = item['colostrum_given'] == true;
    final complications = item['complications']?.toString() ?? '';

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
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary),
                        ),
                      ),
                      _easeChip(ease, iconColor, iconBg),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // Date
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 13, color: context.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        calvingDate,
                        style: TextStyle(fontSize: 12, color: context.textSecondary),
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
                        _chip('Tag: $calfTag', const Color(0xFF475569), context.neutralBgColor),
                      _sexChip(calfSex),
                      if (birthWeight != null && birthWeight.toString().isNotEmpty)
                        _chip('${birthWeight}kg', const Color(0xFF475569), context.neutralBgColor),
                      calfAlive
                          ? _chip('Calf Alive', const Color(0xFF16A34A), context.successBorderColor)
                          : _chip('Stillbirth', const Color(0xFFDC2626), context.errorBgColor),
                      if (calfAlive && colostrumGiven)
                        _chip('Colostrum ✓', const Color(0xFF2563EB), context.infoBgColor),
                    ],
                  ),
                  // Complications
                  if (complications.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    const Text(
                      'Complications: ',
                      style: TextStyle(fontSize: 11, color: Color(0xFFDC2626)),
                    ),
                    Text(
                      complications,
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
        return _chip('M', const Color(0xFF2563EB), context.infoBgColor);
      case 'female':
        return _chip('F', const Color(0xFFDB2777), context.pinkBgColor);
      default:
        return _chip('Unknown', const Color(0xFF64748B), context.neutralBgColor);
    }
  }

  (Color, Color) _easeColors(String ease) {
    switch (ease) {
      case 'assisted':
        return (const Color(0xFFD97706), context.warningBgColor);
      case 'difficult':
        return (const Color(0xFFEA580C), const Color(0xFFFFEDD5));
      case 'caesarean':
        return (const Color(0xFFDC2626), context.errorBgColor);
      default:
        return (const Color(0xFF16A34A), context.successBorderColor);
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
    String recordedBy = '';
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
          title: Text('breeding_calving_records'.tr(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CowTagAutocomplete(
                  onSelected: (tag) async {
                    setSt(() => cowTag = tag);
                    final existingCount = await _previousCalvingCount(tag);
                    // Ignore if another cow was picked meanwhile.
                    if (cowTag != tag || !ctx.mounted) return;
                    setSt(() {
                      calfTagCtrl.text =
                          '$tag-C${(existingCount + 1).toString().padLeft(2, '0')}';
                    });
                  },
                  onQrScan: () async {
                    final result = await Navigator.of(context).push<Map<String, dynamic>>(
                      MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
                    if (result != null) {
                      final tag = result['tag_number']?.toString() ?? '';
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
                    Text('Calf Alive', style: TextStyle(fontSize: 14, color: context.textPrimary)),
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
                      Text('Colostrum Given', style: TextStyle(fontSize: 14, color: context.textPrimary)),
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
                StaffDropdown(
                  label: 'Recorded By',
                  onChanged: (name) => recordedBy = name,
                  includeNoneOption: true,
                ),
                const SizedBox(height: 10),
                _dialogTf(notesCtrl, 'Notes (optional)'),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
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
                  'birth_weight_kg': weightCtrl.text.trim().isEmpty
                      ? null
                      : double.tryParse(weightCtrl.text.trim()),
                  'calf_alive': calfAlive,
                  'colostrum_given': calfAlive ? colostrumGiven : false,
                  'complications': complicationsCtrl.text.trim().isEmpty ? null : complicationsCtrl.text.trim(),
                  if (recordedBy.trim().isNotEmpty) 'recorded_by': recordedBy.trim(),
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
              child: Text('common_save'.tr()),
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
            title: Text('common_delete'.tr()),
            content: const Text('Remove this calving record? This cannot be undone.'),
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
    return const EmptyStateWidget(
      icon: Icons.child_care_outlined,
      title: 'No Calving Records',
      subtitle: 'Calving events and newborn calf records will appear here.',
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
