import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:calviq/widgets/cow_tag_autocomplete.dart';
import 'package:calviq/widgets/animal_picker_scanner.dart';
import 'package:calviq/widgets/staff_dropdown.dart';
import '../../services/heat_detection_service.dart';
import '../../services/paginated_list_controller.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../widgets/empty_state.dart';

class HeatDetectionScreen extends StatefulWidget {
  const HeatDetectionScreen({super.key});

  @override
  State<HeatDetectionScreen> createState() => _HeatDetectionScreenState();
}

class _HeatDetectionScreenState extends State<HeatDetectionScreen> {
  // Server-side pagination: records are loaded 50 at a time as the user
  // scrolls; the action filter and the cow-tag search are applied by the server.
  final _list = PaginatedListController(endpoint: '/heat-detection');
  Timer? _searchDebounce;
  String _filter = 'all';
  final _searchCtrl = TextEditingController();

  static const _pink = Color(0xFFDB2777);
  Color get _pinkBg => context.pinkBgColor;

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
  /// after add / delete).
  Future<void> _load() => _list.refresh();

  // Same params HeatDetectionService.getHeatEvents sent: `action` (legacy
  // filter on action_taken) and `cow_tag` (case-insensitive contains).
  Map<String, String?> _serverFilters() => {
        'action': _filter == 'all' ? null : _filter,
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
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'breeding_heat_detection'.tr(),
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
        backgroundColor: _pink,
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
                    child: CircularProgressIndicator(color: _pink),
                  )
                : _filtered.isEmpty
                    ? (_list.hasError ? _buildError() : _emptyState())
                    : RefreshIndicator(
                        color: _pink,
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
            icon: const Icon(Icons.refresh, size: 18, color: _pink),
            label: Text('common_failed'.tr(), style: const TextStyle(color: _pink)),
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
            child: CircularProgressIndicator(strokeWidth: 2.5, color: _pink)),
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
      ('none', 'Observed'),
      ('inseminated', 'Inseminated'),
      ('scheduled_ai', 'AI Scheduled'),
    ];

    return Container(
      color: context.surfaceColor,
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
                    selectedColor: _pink,
                    backgroundColor: context.neutralBgColor,
                    checkmarkColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide(
                      color: selected ? _pink : context.borderColor,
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
                fillColor: context.bgColor,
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
    final eventDate = event['observation_date']?.toString() ?? event['event_date']?.toString();
    final intensity = event['intensity']?.toString() ?? 'moderate';
    final action = event['action_taken']?.toString() ?? event['action']?.toString() ?? 'none';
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
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  if (eventDate != null && eventDate.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      _fmtDate(eventDate),
                      style: TextStyle(fontSize: 12, color: context.textSecondary),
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
                          context.infoBgColor,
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
              tooltip: 'common_delete'.tr(),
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
        bg = context.successBorderColor;
        break;
      case 'strong':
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
        bg = context.successBorderColor;
        break;
      case 'scheduled_ai':
        color = const Color(0xFF2563EB);
        bg = context.infoBgColor;
        break;
      default:
        color = const Color(0xFF64748B);
        bg = context.neutralBgColor;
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
    return const EmptyStateWidget(
      icon: Icons.thermostat_outlined,
      title: 'No Heat Detection Records',
      subtitle: 'Detected heat cycles and oestrus events will be recorded here.',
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
        builder: (ctx, setSt) {
          void applyTemplate(String label, String intensityVal, List<String> signs, String actionVal) {
            setSt(() {
              intensity = intensityVal;
              selectedSigns = List.from(signs);
              action = actionVal;
            });
          }

          Widget _templateBtn(String label, String emoji, Color color, Color bg,
              String intensityVal, List<String> signs, String actionVal) {
            final isActive = intensity == intensityVal && signs.every((s) => selectedSigns.contains(s));
            return Expanded(
              child: GestureDetector(
                onTap: () => applyTemplate(label, intensityVal, signs, actionVal),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  decoration: BoxDecoration(
                    color: isActive ? color : bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isActive ? color : color.withValues(alpha: 0.3)),
                  ),
                  child: Column(children: [
                    Text(emoji, style: const TextStyle(fontSize: 18)),
                    const SizedBox(height: 2),
                    Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                        color: isActive ? Colors.white : color), textAlign: TextAlign.center),
                  ]),
                ),
              ),
            );
          }

          return AlertDialog(
          title: Text(
            'Record Heat Event',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quick-fill templates
                Text('Quick Fill', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.textSecondary)),
                const SizedBox(height: 6),
                Row(children: [
                  _templateBtn('Strong\nHeat', '🔴', const Color(0xFFDC2626), const Color(0xFFFEF2F2),
                      'strong', ['standing_heat', 'mounting', 'discharge'], 'scheduled_ai'),
                  const SizedBox(width: 6),
                  _templateBtn('Moderate\nHeat', '🟡', const Color(0xFFD97706), const Color(0xFFFFFBEB),
                      'moderate', ['standing_heat', 'restlessness'], 'none'),
                  const SizedBox(width: 6),
                  _templateBtn('Mild /\nSuspected', '🟢', const Color(0xFF16A34A), const Color(0xFFF0FDF4),
                      'mild', ['restlessness'], 'none'),
                ]),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                CowTagAutocomplete(
                  onSelected: (tag) => cowTag = tag,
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
                      color: context.infoBgColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: context.infoBorderColor),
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
                Text(
                  'Heat Signs',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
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
                  onChanged: (name) => observedBy = name,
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
              child: Text('common_cancel'.tr()),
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
                  'observation_date': dateValue,
                  'intensity': intensity,
                  'heat_signs': selectedSigns.join(','),
                  'action_taken': action,
                  'observed_by': observedBy.isEmpty ? null : observedBy,
                  'notes': notesCtrl.text.trim().isEmpty
                      ? null
                      : notesCtrl.text.trim(),
                });
                if (!mounted) return;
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
                child: Text('common_cancel'.tr()),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'common_delete'.tr(),
                  style: const TextStyle(color: Color(0xFFDC2626)),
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
