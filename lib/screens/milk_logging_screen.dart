import 'package:calviq/widgets/animal_search_sheet.dart';
import 'package:calviq/services/milk_service.dart';
import 'package:calviq/services/farm_settings_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../widgets/empty_state.dart';
import '../widgets/animal_picker_scanner.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class MilkLoggingScreen extends StatefulWidget {
  const MilkLoggingScreen({super.key});

  @override
  State<MilkLoggingScreen> createState() => _MilkLoggingScreenState();
}

class _MilkLoggingScreenState extends State<MilkLoggingScreen>
    with SingleTickerProviderStateMixin {
  String _selectedCow = '';
  String _selectedCowTag = '';
  DateTime _selectedDate = DateTime.now();

  // One controller per session — keyed by session ID
  final _milkCtrls = <String, TextEditingController>{
    'morning': TextEditingController(),
    'midday':  TextEditingController(),
    'evening': TextEditingController(),
  };
  final _sccCtrl     = TextEditingController();
  final _fatCtrl     = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _lactoseCtrl = TextEditingController();
  final _laneCtrl    = TextEditingController();
  final _durationCtrl= TextEditingController();

  List<Map<String, dynamic>> _cows = [];
  bool _isLoadingCows = false;
  bool _isSaving = false;
  String? _loadError;
  // Sessions configured for this farm (loaded once from farm settings)
  List<MilkingSession> _farmSessions = [];
  bool _sessionsLoaded = false;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadFarmSessions();
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in _milkCtrls.values) { c.dispose(); }
    for (final c in [_sccCtrl, _fatCtrl, _proteinCtrl, _lactoseCtrl, _laneCtrl, _durationCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadFarmSessions() async {
    try {
      final sessions = await FarmSettingsService.getMilkingSessions();
      if (mounted) {
        setState(() {
          _farmSessions = sessions;
        });
      }
    } catch (e) {
      debugPrint('Failed to load farm sessions: $e');
      if (mounted) setState(() => _loadError = e.toString());
    } finally {
      if (mounted) setState(() => _sessionsLoaded = true);
    }
  }

  // ─── Missing previous-session check ──────────────────────────────────────

  static const _sessionMeta = {
    'morning': (label: 'Morning', icon: Icons.wb_sunny_outlined,   color: Color(0xFFF59E0B)),
    'midday':  (label: 'Midday',  icon: Icons.sunny,                color: Color(0xFFEA580C)),
    'evening': (label: 'Evening', icon: Icons.nights_stay_outlined, color: Color(0xFF7C3AED)),
  };

  /// Called whenever a cow is selected. Checks if the previous day has
  /// unrecorded sessions for that cow and prompts for reasons if so.
  Future<void> _checkMissingPreviousSessions(String cowId) async {
    // Only check when the entry date is today (not historical catch-up)
    final now = DateTime.now();
    final isToday = _selectedDate.year  == now.year  &&
                    _selectedDate.month == now.month &&
                    _selectedDate.day   == now.day;
    if (!isToday) return;

    final prevDate = now.subtract(const Duration(days: 1));
    final prevDateStr = DateFormat('yyyy-MM-dd').format(prevDate);

    try {
      final r = await MilkService.getMissingSessions(cowId, prevDateStr);
      final missing = List<String>.from(r['missing_sessions'] ?? []);
      if (missing.isNotEmpty && mounted) {
        await _showMissingPreviousSheet(cowId, prevDate, missing);
      }
    } catch (_) {}
  }

  /// Bottom sheet that shows yesterday's unrecorded sessions and collects reasons,
  /// then saves those reasons to the previous day's entry.
  Future<void> _showMissingPreviousSheet(
    String cowId, DateTime prevDate, List<String> missing,
  ) async {
    final dateLabel = DateFormat('EEE, MMM d').format(prevDate);
    final prevDateStr = DateFormat('yyyy-MM-dd').format(prevDate);
    final selected = <String, String?>{for (final s in missing) s: null};
    final otherCtrls = <String, TextEditingController>{
      for (final s in missing) s: TextEditingController(),
    };

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,       // force user to answer before entering today
      enableDrag: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          initialChildSize: 0.72,
          maxChildSize: 0.95,
          minChildSize: 0.6,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: ctx.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                decoration: BoxDecoration(
                  color: context.amberBgColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 26),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Missing milk entries',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                      Text('$_selectedCowTag  ·  $dateLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Color(0xFFB45309))),
                    ],
                  )),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                child: Text(
                  'The ${missing.length > 1 ? "sessions below were" : "session below was"} not recorded yesterday.\nPlease explain before adding today\'s entry.',
                  style: TextStyle(fontSize: 12, color: ctx.textSecondary, height: 1.5),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: [
                    ...missing.map((session) {
                      final v = _sessionMeta[session];
                      if (v == null) return const SizedBox.shrink();
                      final isSelected = selected[session] != null;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(
                                width: 30, height: 30,
                                decoration: BoxDecoration(
                                  color: v.color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(v.icon, color: v.color, size: 15),
                              ),
                              const SizedBox(width: 8),
                              Text('${v.label} — not recorded',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v.color)),
                            ]),
                            const SizedBox(height: 8),
                            Text('Select reason:', style: TextStyle(fontSize: 12, color: ctx.textSecondary)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8, runSpacing: 8,
                              children: _zeroReasons.map((reason) {
                                final isSel = selected[session] == reason;
                                return GestureDetector(
                                  onTap: () => setSheet(() => selected[session] = reason),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isSel ? v.color : context.neutralBgColor,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: isSel ? v.color : ctx.borderColor, width: 1.5),
                                    ),
                                    child: Text(reason,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                        color: isSel ? Colors.white : ctx.textPrimary,
                                      )),
                                  ),
                                );
                              }).toList(),
                            ),
                            if (selected[session] == 'Other') ...[
                              const SizedBox(height: 8),
                              TextField(
                                controller: otherCtrls[session],
                                decoration: InputDecoration(
                                  hintText: 'Describe the reason...',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  filled: true, fillColor: context.inputFillColor,
                                ),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ],
                            if (isSelected)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(children: [
                                  const Icon(Icons.check_circle, size: 14, color: Color(0xFF15803D)),
                                  const SizedBox(width: 4),
                                  Text('Reason recorded for ${v.label}',
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF15803D))),
                                ]),
                              ),
                            const SizedBox(height: 4),
                            const Divider(),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity, height: 50,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: const Text('Save & Continue to Today',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF15803D),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () async {
                          // Validate all sessions have reasons
                          for (final s in missing) {
                            if (selected[s] == null) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                content: Text('Please select a reason for ${_sessionMeta[s]!.label}'),
                                backgroundColor: const Color(0xFFDC2626),
                                duration: const Duration(seconds: 2),
                              ));
                              return;
                            }
                          }
                          // Build reason map
                          String? morningReason, middayReason, eveningReason;
                          for (final s in missing) {
                            final r = selected[s]!;
                            final text = r == 'Other'
                              ? (otherCtrls[s]?.text.trim().isEmpty ?? true ? 'Other' : otherCtrls[s]?.text.trim() ?? '')
                              : r;
                            if (s == 'morning') morningReason = text;
                            if (s == 'midday')  middayReason  = text;
                            if (s == 'evening') eveningReason = text;
                          }
                          // Save reasons to yesterday's entry (milk=0, just the reasons)
                          await MilkService.logMilk(
                            cowId:             cowId,
                            date:              prevDateStr,
                            morningMilk:       0,
                            middayMilk:        0,
                            eveningMilk:       0,
                            morningZeroReason: morningReason,
                            middayZeroReason:  middayReason,
                            eveningZeroReason: eveningReason,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Skip for now',
                        style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
    for (final c in otherCtrls.values) { c.dispose(); }
  }

  // Cows are picked from a server-side search sheet (30 at a time) instead
  // of a dropdown over the whole herd.
  static Map<String, dynamic> _mapCow(Map<String, dynamic> c) => {
        'id':            c['id']?.toString() ?? '',
        'tag_number':    c['tag_number']?.toString() ?? 'N/A',
        'serial_number': c['serial_number']?.toString() ?? '',
        'breed':         c['breed']?.toString() ?? '',
      };

  static String _cowLabel(Map<String, dynamic> cow) =>
      '${cow['tag_number']}${(cow['serial_number'] ?? '').toString().isNotEmpty ? ' · ${cow['serial_number']}' : ''} — ${cow['breed']}';

  void _selectCow(Map<String, dynamic> cow) {
    final id = cow['id']?.toString() ?? '';
    if (id.isEmpty) return;
    setState(() {
      if (_cows.every((c) => c['id'] != id)) _cows.add(cow);
      _selectedCow    = id;
      _selectedCowTag = cow['tag_number']?.toString() ?? '';
    });
    _checkMissingPreviousSessions(id);
  }

  Future<void> _openCowPicker() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => AnimalSearchSheet(
        includeCalves: false,
        selectedId: _selectedCow,
        mapCow: _mapCow,
        mapCalf: _mapCow,
        displayName: _cowLabel,
      ),
    );
    if (picked != null && mounted) _selectCow(picked);
  }

  double get _totalMilk => _milkCtrls.values
      .fold(0.0, (sum, c) => sum + (double.tryParse(c.text) ?? 0));

  // Sessions that are 0 (or empty) and need a reason before saving
  static const List<String> _zeroReasons = [
    'Not milked this session',
    'Not applicable — farm only does 2 milkings',
    'Cow sick / under treatment',
    'Dry period',
    'Mastitis suspected',
    'Calf nursing',
    'Heat / Estrus',
    'Post-calving rest',
    'Refused milking',
    'Equipment issue',
    'Other',
  ];

  Future<void> _save() async {
    if (_selectedCow.isEmpty) {
      _snack('entry_please_select_cow'.tr(), isError: true);
      return;
    }

    // Only read values for sessions this farm actually uses
    final configuredIds = _farmSessions.map((s) => s.id).toSet();
    final morning = configuredIds.contains('morning') ? (double.tryParse(_milkCtrls['morning']!.text) ?? 0) : 0.0;
    final midday  = configuredIds.contains('midday')  ? (double.tryParse(_milkCtrls['midday']!.text)  ?? 0) : 0.0;
    final evening = configuredIds.contains('evening') ? (double.tryParse(_milkCtrls['evening']!.text) ?? 0) : 0.0;

    final sessionMeta = {
      'morning': const _ZeroSession('Morning', Color(0xFFF59E0B), Icons.wb_sunny_outlined),
      'midday':  const _ZeroSession('Midday',  Color(0xFFEA580C), Icons.sunny),
      'evening': const _ZeroSession('Evening', Color(0xFF7C3AED), Icons.nights_stay_outlined),
    };
    // KEY RULE: only ask reason when user EXPLICITLY typed "0".
    // A blank field = session hasn't happened yet (morning entry ≠ evening didn't happen).
    final List<_ZeroSession> zeroSessions = _farmSessions
        .where((s) {
          final text = _milkCtrls[s.id]!.text.trim();
          return text.isNotEmpty && (double.tryParse(text) ?? -1) == 0;
        })
        .map((s) => sessionMeta[s.id]!)
        .toList();

    String? morningZeroReason;
    String? middayZeroReason;
    String? eveningZeroReason;

    if (zeroSessions.isNotEmpty) {
      final allZero = zeroSessions.length == _farmSessions.length;
      final reasons = await _showZeroReasonSheet(zeroSessions, allZero: allZero);
      if (reasons == null) return; // user dismissed — don't save
      morningZeroReason = reasons['Morning'];
      middayZeroReason  = reasons['Midday'];
      eveningZeroReason = reasons['Evening'];
    }

    setState(() => _isSaving = true);
    try {
      final result = await MilkService.logMilk(
        cowId:              _selectedCow,
        date:               DateFormat('yyyy-MM-dd').format(_selectedDate),
        morningMilk:        morning,
        middayMilk:         midday,
        eveningMilk:        evening,
        morningZeroReason:  morningZeroReason,
        middayZeroReason:   middayZeroReason,
        eveningZeroReason:  eveningZeroReason,
        scc:                int.tryParse(_sccCtrl.text),
        fatPct:             double.tryParse(_fatCtrl.text),
        proteinPct:         double.tryParse(_proteinCtrl.text),
        lactosePct:         double.tryParse(_lactoseCtrl.text),
        parlourLane:        _laneCtrl.text.trim().isEmpty ? null : _laneCtrl.text.trim(),
        milkingDurationMin: double.tryParse(_durationCtrl.text),
      );
      if (result.containsKey('id') || result.containsKey('message')) {
        _snack('entry_milk_saved'.tr());
        _reset();
      } else {
        _snack('entry_milk_failed'.tr(), isError: true);
      }
    } catch (e) {
      _snack('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Shows a bottom sheet asking the user why each zero-milk session had no milk.
  /// Returns a map of session name → reason string, or null if user dismissed.
  Future<Map<String, String>?> _showZeroReasonSheet(
    List<_ZeroSession> sessions, {
    required bool allZero,
  }) async {
    final selected = <String, String?>{for (final s in sessions) s.name: null};
    final otherCtrls = <String, TextEditingController>{
      for (final s in sessions) s.name: TextEditingController(),
    };

    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => DraggableScrollableSheet(
          initialChildSize: allZero ? 0.55 : 0.75,
          maxChildSize: 0.95,
          minChildSize: 0.4,
          builder: (ctx, scrollCtrl) => Container(
            decoration: BoxDecoration(
              color: ctx.cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Handle bar
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Center(
                    child: Container(
                      width: 40, height: 4,
                      decoration: BoxDecoration(
                        color: ctx.borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: context.amberBgColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.info_outline, color: Color(0xFFF59E0B), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(
                          allZero ? 'Why no milk today?' : 'Explain zero milk sessions',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ctx.textPrimary),
                        ),
                        Text(
                          '$_selectedCowTag  ·  ${DateFormat('EEE, MMM d').format(_selectedDate)}',
                          style: TextStyle(fontSize: 12, color: ctx.textSecondary),
                        ),
                      ]),
                    ),
                  ]),
                ),
                const Divider(height: 1),
                // Content
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    children: [
                      // If all zero, show one combined reason picker
                      if (allZero) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'No milk was recorded for any session. Select one reason that applies to all:',
                            style: TextStyle(fontSize: 13, color: ctx.textSecondary),
                          ),
                        ),
                        _reasonChips(
                          sessionName: '__all__',
                          selected: selected,
                          otherCtrls: otherCtrls,
                          setSheet: setSheet,
                          allZeroMode: true,
                          allZeroSessions: sessions,
                        ),
                      ] else ...[
                        // Per-session reason pickers
                        ...sessions.map((s) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Container(
                                  width: 28, height: 28,
                                  decoration: BoxDecoration(
                                    color: s.color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(s.icon, color: s.color, size: 14),
                                ),
                                const SizedBox(width: 8),
                                Text('${s.name} — 0 L',
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: s.color)),
                                const SizedBox(width: 4),
                                const Text('*', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold)),
                              ]),
                              const SizedBox(height: 6),
                              Text('Why was this session 0?',
                                style: TextStyle(fontSize: 12, color: ctx.textSecondary)),
                              const SizedBox(height: 8),
                              _reasonChips(
                                sessionName: s.name,
                                selected: selected,
                                otherCtrls: otherCtrls,
                                setSheet: setSheet,
                                allZeroMode: false,
                                allZeroSessions: [],
                              ),
                              const Divider(height: 24),
                            ],
                          ),
                        )),
                      ],
                      // Continue button
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.save_alt, size: 18),
                          label: Text('entry_save'.tr(),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF15803D),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () {
                            // Validate all sessions have a reason selected
                            for (final s in sessions) {
                              final key = allZero ? '__all__' : s.name;
                              if (selected[key] == null) {
                                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                  content: Text(allZero
                                    ? 'Please select a reason'
                                    : 'Please select a reason for ${s.name}'),
                                  backgroundColor: const Color(0xFFDC2626),
                                  duration: const Duration(seconds: 2),
                                ));
                                return;
                              }
                            }
                            // Build result map
                            final result = <String, String>{};
                            for (final s in sessions) {
                              final key = allZero ? '__all__' : s.name;
                              final r = selected[key]!;
                              final text = r == 'Other'
                                ? otherCtrls[key]!.text.trim().isEmpty ? 'Other' : otherCtrls[key]!.text.trim()
                                : r;
                              result[s.name] = text;
                            }
                            Navigator.pop(ctx, result);
                          },
                        ),
                      ),
                      // Skip all option
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('common_cancel'.tr(),
                          style: TextStyle(fontSize: 13, color: ctx.textSecondary)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    for (final c in otherCtrls.values) { c.dispose(); }
    return result;
  }

  Widget _reasonChips({
    required String sessionName,
    required Map<String, String?> selected,
    required Map<String, TextEditingController> otherCtrls,
    required StateSetter setSheet,
    required bool allZeroMode,
    required List<_ZeroSession> allZeroSessions,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _zeroReasons.map((reason) {
            final isSelected = selected[sessionName] == reason;
            return GestureDetector(
              onTap: () => setSheet(() {
                selected[sessionName] = reason;
                // In allZero mode, apply same reason to all sessions
                if (allZeroMode) {
                  for (final s in allZeroSessions) { selected[s.name] = reason; }
                }
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF15803D) : context.neutralBgColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF15803D) : context.borderColor,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  reason,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : context.textPrimary,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (selected[sessionName] == 'Other') ...[
          const SizedBox(height: 10),
          TextField(
            controller: otherCtrls[sessionName],
            decoration: InputDecoration(
              hintText: 'Describe the reason...',
              hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFF15803D)),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: context.inputFillColor,
            ),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ],
    );
  }

  void _reset() {
    setState(() {
      _selectedCow = '';
      _selectedCowTag = '';
    });
    for (final c in _milkCtrls.values) { c.clear(); }
    for (final c in [_sccCtrl, _fatCtrl, _proteinCtrl, _lactoseCtrl, _laneCtrl, _durationCtrl]) {
      c.clear();
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? const Color(0xFFDC2626) : const Color(0xFF15803D),
      duration: const Duration(seconds: 3),
    ));
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF15803D)),
        ),
        child: child!,
      ),
    );
    if (d != null) setState(() => _selectedDate = d);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF15803D),
          unselectedLabelColor: context.textSecondary,
          indicatorColor: const Color(0xFF15803D),
          indicatorWeight: 2,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: 'entry_milk_production'.tr()),
            Tab(text: 'entry_quality_metrics'.tr()),
          ],
        ),
        Expanded(child: TabBarView(
          controller: _tabController,
          children: [
            _sessionsTab(),
            _qualityTab(),
          ],
        )),
      ])),
      bottomNavigationBar: _saveButton(),
    );
  }

  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20),
        padding: EdgeInsets.zero,
      ),
      const SizedBox(width: 8),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('milk_log_milk'.tr(), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text(DateFormat('EEE, MMM d').format(_selectedDate),
          style: TextStyle(fontSize: 12, color: context.textSecondary)),
      ])),
      TextButton.icon(
        onPressed: _pickDate,
        icon: const Icon(Icons.calendar_today, size: 14),
        label: Text('health_date'.tr(), style: const TextStyle(fontSize: 13)),
        style: TextButton.styleFrom(foregroundColor: const Color(0xFF15803D)),
      ),
    ]),
  );

  // Visual config for each session
  static const _sessionVisuals = {
    'morning': (label: 'Morning', icon: Icons.wb_sunny_outlined,      color: Color(0xFFF59E0B)),
    'midday':  (label: 'Midday',  icon: Icons.sunny,                   color: Color(0xFFEA580C)),
    'evening': (label: 'Evening', icon: Icons.nights_stay_outlined,    color: Color(0xFF7C3AED)),
  };

  Widget _sessionsTab() {
    if (!_sessionsLoaded) {
      if (_loadError != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 40),
              const SizedBox(height: 12),
              Text(_loadError!, textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFDC2626))),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() { _loadError = null; _sessionsLoaded = false; });
                  _loadFarmSessions();
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        );
      }
      return const Center(child: CircularProgressIndicator(color: Color(0xFF15803D)));
    }
    if (_farmSessions.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.edit_note_outlined,
        title: 'No Sessions Today',
        subtitle: 'Set up milking sessions in your farm settings to start logging daily production.',
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _cowSelector(),
        const SizedBox(height: 16),
        if (_selectedCow.isNotEmpty && _totalMilk > 0)
          _totalCard(),
        const SizedBox(height: 16),
        // Only show sessions configured for this farm
        for (int i = 0; i < _farmSessions.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Builder(builder: (_) {
            final s = _farmSessions[i];
            final v = _sessionVisuals[s.id]!;
            final sessionLabelKey = s.id == 'morning' ? 'entry_morning' : s.id == 'midday' ? 'entry_midday' : 'entry_evening';
            return _sessionCard(sessionLabelKey.tr(), v.icon, v.color, _milkCtrls[s.id]!);
          }),
        ],
        // Settings hint
        const SizedBox(height: 12),
        _milkingScheduleBadge(),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _milkingScheduleBadge() => GestureDetector(
    onTap: _showMilkingScheduleSelector,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.successBgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(children: [
        const Icon(Icons.schedule, size: 14, color: Color(0xFF15803D)),
        const SizedBox(width: 6),
        Text(
          '${_farmSessions.length}x daily milking: ${_farmSessions.map((s) => s.label).join(' + ')}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF166534), fontWeight: FontWeight.w500),
        ),
        const Spacer(),
        const Text('Change', style: TextStyle(fontSize: 11, color: Color(0xFF15803D), fontWeight: FontWeight.w600)),
      ]),
    ),
  );

  Future<void> _showMilkingScheduleSelector() async {
    final allOptions = [
      ('morning', 'Morning', Icons.wb_sunny_outlined,   const Color(0xFFF59E0B)),
      ('midday',  'Midday',  Icons.sunny,                const Color(0xFFEA580C)),
      ('evening', 'Evening', Icons.nights_stay_outlined, const Color(0xFF7C3AED)),
    ];
    final current = _farmSessions.map((s) => s.id).toSet();
    final selected = <String>{...current};

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          decoration: BoxDecoration(
            color: ctx.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: ctx.borderColor, borderRadius: BorderRadius.circular(2)),
              )),
              const SizedBox(height: 16),
              Text('Milking Schedule', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ctx.textPrimary)),
              const SizedBox(height: 4),
              Text('Select which sessions your farm milks each day',
                style: TextStyle(fontSize: 12, color: ctx.textSecondary)),
              const SizedBox(height: 20),
              ...allOptions.map((opt) {
                final (id, label, icon, color) = opt;
                final isOn = selected.contains(id);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => setSheet(() {
                      if (isOn && selected.length > 1) { selected.remove(id); }
                      else { selected.add(id); }
                    }),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: isOn ? color.withValues(alpha: 0.08) : ctx.bgColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isOn ? color : ctx.borderColor,
                          width: isOn ? 1.5 : 1,
                        ),
                      ),
                      child: Row(children: [
                        Icon(icon, color: isOn ? color : ctx.iconColor, size: 20),
                        const SizedBox(width: 12),
                        Text(label, style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600,
                          color: isOn ? ctx.textPrimary : ctx.textSecondary,
                        )),
                        const Spacer(),
                        Icon(
                          isOn ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: isOn ? color : ctx.borderColor,
                          size: 22,
                        ),
                      ]),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    // Keep sessions in morning→midday→evening order
                    final ordered = ['morning', 'midday', 'evening']
                        .where((id) => selected.contains(id))
                        .toList();
                    Navigator.pop(ctx);
                    final ok = await FarmSettingsService.saveMilkingSessions(ordered);
                    if (ok) {
                      final sessions = await FarmSettingsService.getMilkingSessions();
                      if (mounted) setState(() => _farmSessions = sessions);
                    }
                    if (mounted) {
                      _snack(ok ? 'entry_milk_saved'.tr() : 'entry_milk_failed'.tr(),
                        isError: !ok);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text('common_save'.tr(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qualityTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.successBgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: const Text(
          'Quality data is optional. Record SCC, fat%, and protein% for quality monitoring and alerts.',
          style: TextStyle(fontSize: 12, color: Color(0xFF166534)),
        ),
      ),
      const SizedBox(height: 16),
      _qualityField('entry_scc'.tr(), 'entry_scc_hint'.tr(), _sccCtrl, icon: Icons.science_outlined),
      const SizedBox(height: 12),
      _qualityField('entry_fat'.tr(), 'entry_fat_hint'.tr(), _fatCtrl, icon: Icons.water_drop_outlined),
      const SizedBox(height: 12),
      _qualityField('entry_protein'.tr(), 'entry_protein_hint'.tr(), _proteinCtrl, icon: Icons.biotech_outlined),
      const SizedBox(height: 12),
      _qualityField('Lactose %', 'e.g. 4.6', _lactoseCtrl, icon: Icons.opacity),
      const SizedBox(height: 16),
      const Divider(),
      const SizedBox(height: 12),
      Text('Parlour Info', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
      const SizedBox(height: 10),
      _qualityField('Parlour Lane', 'e.g. Lane 3', _laneCtrl, icon: Icons.straighten, isText: true),
      const SizedBox(height: 12),
      _qualityField('Milking Duration (min)', 'e.g. 8.5', _durationCtrl, icon: Icons.timer_outlined),
      const SizedBox(height: 80),
    ],
  );

  Widget _cowSelector() => Container(
    decoration: BoxDecoration(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.borderColor),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        child: Row(children: [
          const Icon(Icons.pets, size: 16, color: Color(0xFF15803D)),
          const SizedBox(width: 6),
          Text('entry_select_animal'.tr(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
          const Spacer(),
          if (_isLoadingCows) const SizedBox(
            width: 16, height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF15803D)),
          ),
        ]),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          Expanded(
            // same look as the old dropdown; opens a server-side search sheet
            child: Builder(builder: (context) {
              final cow = _cows.firstWhere((c) => c['id'] == _selectedCow,
                  orElse: () => const <String, dynamic>{});
              return InkWell(
                onTap: _openCowPicker,
                child: SizedBox(
                  height: 48,
                  child: Row(children: [
                    Expanded(
                      child: Text(
                        cow.isEmpty ? 'entry_select_animal_placeholder'.tr() : _cowLabel(cow),
                        overflow: TextOverflow.ellipsis,
                        style: cow.isEmpty
                            ? const TextStyle(fontSize: 14, color: Color(0xFF9CA3AF))
                            : const TextStyle(fontSize: 14),
                      ),
                    ),
                    Icon(Icons.keyboard_arrow_down, color: context.textSecondary),
                  ]),
                ),
              );
            }),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan cow tag',
            onPressed: () async {
              final result = await Navigator.of(context).push<Map<String, dynamic>>(
                MaterialPageRoute(builder: (_) => const AnimalPickerScanner()));
              if (result != null) {
                // the scanner already resolved the animal on the server;
                // milk is logged for cows only (as before: calves never matched)
                if (result['is_calf'] != true) _selectCow(_mapCow(result));
              }
            },
          ),
        ]),
      ),
    ]),
  );

  Widget _totalCard() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF15803D), Color(0xFF16A34A)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(children: [
      const Icon(Icons.water_drop, color: Colors.white, size: 24),
      const SizedBox(width: 12),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('milk_todays_total'.tr(), style: const TextStyle(fontSize: 11, color: Colors.white70)),
        Text('${_totalMilk.toStringAsFixed(1)} L',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
      ]),
      const Spacer(),
      Flexible(
        child: Text(_selectedCowTag,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70)),
      ),
    ]),
  );

  Widget _sessionCard(String label, IconData icon, Color color, TextEditingController ctrl) =>
    Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: ctrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: '0.0',
                  suffixText: 'L',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: color),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: context.borderColor),
                  ),
                  filled: true,
                  fillColor: context.inputFillColor,
                ),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 10),
            if ((double.tryParse(ctrl.text) ?? 0) > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${ctrl.text} L', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
              ),
          ]),
        ]),
      ),
    );

  Widget _qualityField(String label, String hint, TextEditingController ctrl,
      {required IconData icon, bool isText = false}) =>
    TextField(
      controller: ctrl,
      keyboardType: isText ? TextInputType.text
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: isText ? [] : [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 18, color: context.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF15803D)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: context.borderColor),
        ),
        filled: true,
        fillColor: context.inputFillColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        labelStyle: TextStyle(fontSize: 13, color: context.textSecondary),
      ),
      style: const TextStyle(fontSize: 14),
    );

  Widget _saveButton() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton.icon(
          onPressed: _isSaving ? null : _save,
          icon: _isSaving
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.save_alt, size: 20),
          label: Text(_isSaving ? 'common_loading'.tr() : 'entry_save'.tr(),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF15803D),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            disabledBackgroundColor: const Color(0xFF86EFAC),
          ),
        ),
      ),
    ),
  );
}

/// Simple data class for a session that has 0 milk and needs a reason.
class _ZeroSession {
  final String name;
  final Color color;
  final IconData icon;
  const _ZeroSession(this.name, this.color, this.icon);
}
