// lib/screens/herd/enhanced_calf_profile_screen.dart
//
// DAIRYPRO V2 — Enhanced Calf Profile (Slide 4: Calf Management)
// REPLACES: lib/screens/calf_profile_screen.dart
//
// Tabs: Overview · Health · Milestones · Timeline
// Quick actions: Milestones · Weight · Move
// Menu: Edit | Milestone | Move | Block | Health | Report | Delete
//
// Uses:
//   CalfApiService — getCalf, getHealthRecords, deleteCalf, moveCalfToBlock, getBlocks
//   CowApiService  — getCowById (dam lookup), getCalfEvents
//   CowOperationService — (via action sheets)
//   herd_action_sheets — showCalfMilestones, showMovementLog

import 'package:calviq/screens/add_calf_screen.dart';
import 'package:calviq/screens/health/add_treatment_screen.dart';
import 'package:calviq/screens/health/report_issue_screen.dart';
import 'package:calviq/screens/herd/event_timeline_widget.dart';
import 'package:calviq/screens/herd/herd_action_sheets.dart';
import 'package:calviq/services/calf_api_service.dart';
import 'package:calviq/services/cow_api_service.dart';
import 'package:calviq/utils/app_theme.dart';
import 'package:calviq/utils/constants.dart';
import 'package:calviq/widgets/empty_state.dart';
import 'package:calviq/widgets/note_dialog.dart';
import 'package:calviq/models/block_model.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:easy_localization/easy_localization.dart';


class EnhancedCalfProfileScreen extends StatefulWidget {
  final String calfId;

  const EnhancedCalfProfileScreen({
    super.key,
    required this.calfId,
  });

  @override
  State<EnhancedCalfProfileScreen> createState() =>
      _EnhancedCalfProfileScreenState();
}

class _EnhancedCalfProfileScreenState
    extends State<EnhancedCalfProfileScreen> {
  bool _loading = true;
  Map<String, dynamic>? _calf;
  String _activeTab = 'overview';
  List<Block> _blocks = [];
  String? _damTag;

  List<Map<String, dynamic>> _healthRecords = [];
  bool _healthLoading = true;
  List<Map<String, dynamic>> _weightHistory = [];
  bool _weightLoading = true;

  static const _tabs = [
    _T('overview', 'Overview', Icons.description),
    _T('health', 'Health', Icons.medical_services),
    _T('milestones', 'Milestones', Icons.flag),
    _T('timeline', 'Timeline', Icons.timeline),
  ];

  double _rf(double base) =>
      MediaQuery.of(context).size.width > 800 ? base * 1.1 : base;

  String _tabLabel(String id) {
    switch (id) {
      case 'overview': return 'cow_profile_tab_overview'.tr();
      case 'health': return 'cow_profile_tab_health'.tr();
      default: return id[0].toUpperCase() + id.substring(1);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    _loadBlocks();
  }

  Future<void> _load() async {
    try {
      final data = await CalfApiService.getCalf(widget.calfId);
      // Dam tag lookup
      String? damTag = data['dam_tag']?.toString();
      if (damTag == null && data['parent_cow_id'] != null) {
        try {
          final parent = await CowApiService.getCowById(data['parent_cow_id'].toString());
          damTag = parent?.tagNumber;
        } catch (_) {}
      }
      if (mounted) setState(() { _calf = data; _damTag = damTag; _loading = false; });
      _loadHealth();
      _loadWeightHistory();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadBlocks() async {
    try { _blocks = await CalfApiService.getBlocks(); } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _loadHealth() async {
    try { _healthRecords = await CalfApiService.getHealthRecords(widget.calfId); } catch (_) {}
    if (mounted) setState(() => _healthLoading = false);
  }

  Future<void> _loadWeightHistory() async {
    try { _weightHistory = await CowApiService.getWeightHistory(calfId: widget.calfId); } catch (_) {}
    if (mounted) setState(() => _weightLoading = false);
  }

  Future<void> _fullRefresh() async {
    setState(() { _loading = true; _healthLoading = true; _weightLoading = true; });
    await _load();
  }

  String _getBlockName(String? blockId) {
    if (blockId == null || blockId.isEmpty) return 'N/A';
    final b = _blocks.where((b) => b.id == blockId);
    return b.isNotEmpty ? b.first.name : 'No block assigned';
  }

  String _fmt(dynamic v) {
    if (v == null) return '—';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(v.toString())); }
    catch (_) { return v.toString(); }
  }

  int? _ageDays() {
    final bd = _calf?['birth_date'];
    if (bd == null) return null;
    try { return DateTime.now().difference(DateTime.parse(bd.toString())).inDays; }
    catch (_) { return null; }
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: _loading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
        : _calf == null
          ? Center(child: Text('cow_profile_not_found'.tr(), style: TextStyle(color: context.textSecondary)))
          : Column(children: [
              _buildAppBar(hp),
              const Divider(height: 1, color: Color(0xFFE7E5E4)),
              Expanded(child: RefreshIndicator(onRefresh: _fullRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _buildHeader(),
                    const SizedBox(height: 16),
                    _buildQuickActions(),
                    const SizedBox(height: 16),
                    _buildTabBar(),
                    const SizedBox(height: 12),
                    _buildTabContent(),
                  ])))),
            ])),
    );
  }

  Widget _buildAppBar(double hp) => Container(color: context.cardColor,
    padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
    child: Row(children: [
      SizedBox(width: 48, height: 48, child: IconButton(onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero)),
      Expanded(child: Center(child: Text(
        _calf?['tag_number']?.toString() ?? 'cow_profile_title'.tr(),
        style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w600, color: context.textPrimary)))),
      SizedBox(width: 48, height: 48, child: IconButton(onPressed: _showMenuOptions,
        icon: const Icon(Icons.more_vert, size: 20), padding: EdgeInsets.zero)),
    ]));

  Widget _buildHeader() {
    final tag = _calf!['tag_number']?.toString() ?? '';
    final ageDays = _ageDays();
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E5E4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 56, height: 56,
            decoration: BoxDecoration(color: context.pinkBgColor, borderRadius: BorderRadius.circular(12)),
            child: Center(child: Text(tag.length > 3 ? tag.substring(tag.length - 3) : tag,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFFEC4899))))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tag, style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
            Text('${_calf!['breed'] ?? ''} • ${_calf!['gender'] ?? ''}',
              style: TextStyle(fontSize: _rf(13), color: context.textSecondary)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: context.pinkBgColor, borderRadius: BorderRadius.circular(8)),
            child: Text('herd_calves'.tr(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFEC4899)))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _metric('add_cow_age'.tr(), ageDays != null ? '${ageDays}d' : '—'),
          _metric('add_calf_dam'.tr(), _damTag ?? '—'),
          _metric('Sire', _calf!['sire_tag']?.toString() ?? '—'),
          _metric('Weight', _calf!['current_weight_kg'] != null ? '${_calf!['current_weight_kg']}kg' : '—'),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _badge('Colostrum', _calf!['colostrum_given'] == true, const Color(0xFFF59E0B)),
          const SizedBox(width: 6),
          _badge('Weaned', _calf!['weaned'] == true, const Color(0xFF7C3AED)),
        ]),
      ]));
  }

  Widget _metric(String lbl, String val) => Expanded(child: Column(children: [
    Text(val, style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w700, color: context.textPrimary)),
    Text(lbl, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
  ]));

  Widget _badge(String lbl, bool done, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: done ? c.withOpacity(0.1) : context.neutralBgColor,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: done ? c : context.borderColor)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, size: 14,
        color: done ? c : const Color(0xFF9CA3AF)),
      const SizedBox(width: 4),
      Text(lbl, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
        color: done ? c : const Color(0xFF9CA3AF))),
    ]));

  Widget _buildQuickActions() {
    final tag = _calf!['tag_number']?.toString() ?? '';
    return SingleChildScrollView(scrollDirection: Axis.horizontal,
      child: Row(children: [
        _aBtn('Milestones', Icons.flag, const Color(0xFFF59E0B), () async {
          final r = await showCalfMilestones(context, calfId: widget.calfId, calfTag: tag);
          if (r == true) _fullRefresh();
        }),
        _aBtn('Weight', Icons.monitor_weight, const Color(0xFF3B82F6), () async {
          final r = await showCalfMilestones(context, calfId: widget.calfId, calfTag: tag);
          if (r == true) _fullRefresh();
        }),
        _aBtn('common_move'.tr(), Icons.swap_horiz, const Color(0xFF059669), () async {
          final r = await showMovementLog(context, cowId: widget.calfId, cowTag: tag, calfId: widget.calfId);
          if (r == true) _fullRefresh();
        }),
      ]));
  }

  Widget _aBtn(String lbl, IconData ic, Color c, VoidCallback fn) => GestureDetector(onTap: fn,
    child: Container(margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ic, size: 16, color: c), const SizedBox(width: 6),
        Text(lbl, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c)),
      ])));

  Widget _buildTabBar() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const BouncingScrollPhysics(),
    child: Row(children: _tabs.map((t) {
      final on = _activeTab == t.id;
      return GestureDetector(onTap: () => setState(() => _activeTab = t.id),
        child: Container(margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppColors.primary : context.cardColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? AppColors.primary : context.borderColor)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(t.icon, size: 14, color: on ? Colors.white : context.textSecondary),
            const SizedBox(width: 6),
            Text(_tabLabel(t.id), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: on ? Colors.white : context.textSecondary)),
          ])));
    }).toList()),
  );

  Widget _buildTabContent() {
    switch (_activeTab) {
      case 'overview': return _overviewTab();
      case 'health': return _healthTab();
      case 'milestones': return _milestonesTab();
      case 'timeline': return EventTimelineWidget(calfId: widget.calfId);
      default: return const SizedBox();
    }
  }

  // ════════════ OVERVIEW ════════════
  Widget _overviewTab() => _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('add_calf_details_section'.tr(), style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: context.textPrimary)),
    const SizedBox(height: 12),
    _row('add_calf_tag'.tr(), _calf!['tag_number']),
    _row('add_calf_serial'.tr(), _calf!['serial_number']),
    _row('add_calf_breed'.tr(), _calf!['breed']),
    _row('add_calf_gender'.tr(), _calf!['gender']),
    _row('add_cow_dob'.tr(), _fmt(_calf!['birth_date'])),
    _row('add_cow_age'.tr(), _ageDays() != null ? '${_ageDays()} days' : '—'),
    _row('Birth Weight', _calf!['birth_weight_kg'] != null ? '${_calf!['birth_weight_kg']} kg' : '—'),
    _row('Current Weight', _calf!['current_weight_kg'] != null ? '${_calf!['current_weight_kg']} kg' : '—'),
    _row('add_calf_block'.tr(), _getBlockName(_calf!['block_id']?.toString())),
    _row('Paddock', _calf!['current_paddock']?.toString()),
    _row('add_calf_dam'.tr(), _damTag),
    _row('Sire (Father)', _calf!['sire_tag']?.toString()),
    if (_calf!['notes'] != null && _calf!['notes'].toString().isNotEmpty) ...[
      const Divider(height: 24),
      Text('add_calf_notes'.tr(), style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
      const SizedBox(height: 6),
      Text(_calf!['notes'].toString(), style: TextStyle(fontSize: _rf(13), color: context.textSecondary)),
    ],
  ]));

  // ════════════ HEALTH ════════════
  Widget _healthTab() {
    if (_healthLoading) return const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));
    if (_healthRecords.isEmpty) return const EmptyStateWidget(
      icon: Icons.health_and_safety_outlined,
      title: 'No Health Records',
      subtitle: 'Health events for this calf will appear here.',
    );
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${'cow_profile_tab_health'.tr()} (${_healthRecords.length})',
        style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: context.textPrimary)),
      const SizedBox(height: 12),
      ..._healthRecords.take(20).map((r) => Container(
        margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          const Icon(Icons.medical_services, size: 16, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r['diagnosis']?.toString() ?? r['type']?.toString() ?? 'health_add_treatment'.tr(),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.textPrimary)),
            if (r['medication_name'] != null)
              Text(r['medication_name'].toString(), style: TextStyle(fontSize: 12, color: context.textSecondary)),
          ])),
          Flexible(child: Text(_fmt(r['treatment_date'] ?? r['date']),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)))),
        ]))),
    ]));
  }

  // ════════════ MILESTONES ════════════
  Widget _milestonesTab() {
    final ageDays = _ageDays() ?? 0;
    final colostrum = _calf!['colostrum_given'] == true;
    final weaned = _calf!['weaned'] == true;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _milestoneCard('Colostrum', 'First colostrum within 6 hours of birth',
        Icons.local_drink, const Color(0xFFF59E0B), done: colostrum,
        doneDate: _fmt(_calf!['colostrum_date']),
        extra: _calf!['colostrum_volume_l'] != null ? 'Volume: ${_calf!['colostrum_volume_l']}L' : null),
      const SizedBox(height: 12),
      _milestoneCard('Weaning', 'Typically at 60-90 days of age',
        Icons.no_food, const Color(0xFF7C3AED), done: weaned,
        doneDate: _fmt(_calf!['weaning_date']),
        extra: _calf!['weaning_weight_kg'] != null ? 'Weight: ${_calf!['weaning_weight_kg']} kg' : null,
        warning: !weaned && ageDays >= 60 ? 'Due for weaning (${ageDays} days old)' : null),
      const SizedBox(height: 12),
      _milestoneCard('Weight Tracking', 'Regular weight monitoring',
        Icons.monitor_weight, const Color(0xFF3B82F6),
        done: _calf!['current_weight_kg'] != null,
        doneDate: _fmt(_calf!['last_weigh_date']),
        extra: _calf!['current_weight_kg'] != null ? 'Current: ${_calf!['current_weight_kg']} kg' : null),
      const SizedBox(height: 16),
      _weightChart(),
    ]);
  }

  Widget _weightChart() {
    if (_weightLoading) {
      return _card(const Center(child: Padding(
        padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: Color(0xFF3B82F6)))));
    }

    // Build data points: optionally prepend birth_weight
    final points = <Map<String, dynamic>>[];
    if (_calf!['birth_weight_kg'] != null && _calf!['birth_date'] != null) {
      points.add({'weigh_date': _calf!['birth_date'], 'weight_kg': _calf!['birth_weight_kg'], 'is_birth': true});
    }
    points.addAll(_weightHistory);

    if (points.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.monitor_weight_outlined,
        title: 'No Weight Records',
        subtitle: 'Weight tracking data for this calf will appear here.',
      );
    }

    double minY = double.infinity, maxY = double.negativeInfinity;
    for (final p in points) {
      final w = double.tryParse(p['weight_kg'].toString()) ?? 0;
      if (w < minY) minY = w;
      if (w > maxY) maxY = w;
    }
    minY = (minY - 5).clamp(0, double.infinity);
    maxY = maxY + 5;

    final spots = <FlSpot>[];
    final labels = <int, String>{};
    for (int i = 0; i < points.length; i++) {
      final w = double.tryParse(points[i]['weight_kg'].toString()) ?? 0;
      spots.add(FlSpot(i.toDouble(), w));
      try {
        final dt = DateTime.parse(points[i]['weigh_date'].toString());
        labels[i] = DateFormat('dd/MM').format(dt);
      } catch (_) {
        labels[i] = 'P${i+1}';
      }
    }

    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Growth Chart', style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: context.textPrimary)),
        Row(children: [
          Text('${points.length} ${'common_record'.tr()}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () async {
              final r = await showCalfMilestones(context, calfId: widget.calfId, calfTag: _calf!['tag_number']?.toString() ?? '');
              if (r == true) { setState(() => _weightLoading = true); _loadWeightHistory(); }
            },
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFF3B82F6).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: const Text('+Add', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF3B82F6))))),
        ]),
      ]),
      const SizedBox(height: 16),
      SizedBox(height: 180, child: LineChart(LineChartData(
        minY: minY, maxY: maxY,
        gridData: FlGridData(
          show: true, drawVerticalLine: false,
          horizontalInterval: (maxY - minY) / 4,
          getDrawingHorizontalLine: (_) => FlLine(color: context.neutralBgColor, strokeWidth: 1)),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 36,
            getTitlesWidget: (v, _) => Text('${v.toStringAsFixed(0)}kg',
              style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))))),
          bottomTitles: AxisTitles(sideTitles: SideTitles(
            showTitles: true, reservedSize: 24,
            getTitlesWidget: (v, _) {
              final idx = v.toInt();
              if (idx < 0 || idx >= spots.length) return const SizedBox();
              final lbl = labels[idx] ?? '';
              return Padding(padding: const EdgeInsets.only(top: 4),
                child: Text(lbl, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))));
            })),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [LineChartBarData(
          spots: spots,
          isCurved: true, curveSmoothness: 0.3,
          color: const Color(0xFF3B82F6), barWidth: 2.5,
          belowBarData: BarAreaData(show: true, color: const Color(0xFF3B82F6).withOpacity(0.08)),
          dotData: FlDotData(
            show: true,
            getDotPainter: (s, _, __, ___) => FlDotCirclePainter(
              radius: 4, color: const Color(0xFF3B82F6),
              strokeWidth: 2, strokeColor: Colors.white)),
        )],
      ))),
    ]));
  }

  Widget _milestoneCard(String title, String desc, IconData ic, Color c,
      {bool done = false, String? doneDate, String? extra, String? warning}) =>
    Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: done ? c.withOpacity(0.5) : const Color(0xFFE7E5E4))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: c.withOpacity(done ? 0.2 : 0.1), borderRadius: BorderRadius.circular(8)),
          child: Icon(done ? Icons.check_circle : ic, color: c, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600,
            color: done ? c : context.textPrimary)),
          Text(desc, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          if (done && doneDate != null && doneDate != '—')
            Text('Completed: $doneDate', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c)),
          if (extra != null) Text(extra, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          if (warning != null) Container(margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: context.warningBgColor, borderRadius: BorderRadius.circular(6)),
            child: Text(warning, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF92400E)))),
        ])),
      ]));

  // ════════════ HELPERS ════════════
  Widget _card(Widget child) => Container(padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE7E5E4))), child: child);

  Widget _row(String label, dynamic value) {
    final v = value?.toString() ?? '—';
    return Padding(padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(width: 120, child: Text(label, style: TextStyle(fontSize: _rf(13), color: context.textSecondary))),
        Expanded(child: Text(v == 'null' || v.isEmpty ? '—' : v,
          style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: context.textPrimary))),
      ]));
  }

  // ════════════ EXISTING ACTIONS (preserved) ════════════

  void _editCalfProfile() {
    if (_calf == null) return;
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddCalfScreen(
          editCalfId: widget.calfId,
          editData: Map<String, dynamic>.from(_calf!),
        ),
      ),
    ).then((updated) {
      if (updated == true && mounted) _load();
    });
  }

  void _deleteCalfWithNote() {
    showDialog(context: context, builder: (ctx) => NoteDialog(
      title: 'cow_profile_delete'.tr(), action: 'common_delete'.tr(),
      cowTag: _calf?['tag_number']?.toString() ?? '',
      onConfirm: (note) async {
        Navigator.pop(ctx);
        try {
          await CalfApiService.deleteCalf(widget.calfId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('cow_profile_delete_success'.tr(args: [_calf?['tag_number']?.toString() ?? ''])), backgroundColor: const Color(0xFF10B981)));
            context.pop();
          }
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${'common_failed'.tr()}: $e'), backgroundColor: const Color(0xFFDC2626)));
        }
      }));
  }

  void _moveToBlockWithNote() {
    if (_blocks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('herd_no_paddocks'.tr())));
      return;
    }
    showDialog(context: context, builder: (ctx) {
      String? selectedBlock;
      return StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
        title: Text('cow_profile_move_title'.tr()),
        content: DropdownButtonFormField<String>(
          value: selectedBlock, hint: Text('cow_profile_select_block'.tr()),
          // CalfApiService.getBlocks returns List<Block>
          items: _blocks.map((b) => DropdownMenuItem(
            value: b.id, child: Text(b.name))).toList(),
          onChanged: (v) => setDlg(() => selectedBlock = v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('common_cancel'.tr())),
          ElevatedButton(
            onPressed: selectedBlock == null ? null : () async {
              Navigator.pop(ctx);
              try {
                // moveCalfToBlock(calfId, blockId)
                await CalfApiService.moveCalfToBlock(widget.calfId, selectedBlock!);
                _fullRefresh();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('herd_moved_success'.tr()), backgroundColor: const Color(0xFF10B981)));
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${'common_failed'.tr()}: $e'), backgroundColor: const Color(0xFFDC2626)));
              }
            },
            child: Text('common_move'.tr())),
        ]));
    });
  }

  // AddTreatmentScreen(animalId:, animalType:) — for calves pass both params
  void _addHealthRecord() {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => AddTreatmentScreen(
        animalId: widget.calfId, animalType: 'calf',
      ))).then((added) {
        if (added == true) _loadHealth();
      });
  }

  // ReportIssueScreen() — no params
  void _reportIssue() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ReportIssueScreen()));
  }

  // ════════════ MENU ════════════
  void _showMenuOptions() {
    final tag = _calf?['tag_number']?.toString() ?? 'Calf';
    showModalBottomSheet(context: context, backgroundColor: context.cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.6, minChildSize: 0.3, maxChildSize: 0.85,
        builder: (context, sc) => Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)), color: context.cardColor),
          child: Column(children: [
            Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 16),
              decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2)))),
            Text('cow_profile_options'.tr(), style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
            const SizedBox(height: 4),
            Text('${'Actions for'} $tag', style: TextStyle(fontSize: _rf(14), color: context.textSecondary)),
            const SizedBox(height: 20),
            Expanded(child: ListView(controller: sc,
              padding: const EdgeInsets.symmetric(horizontal: 20), children: [
              _mOpt(Icons.edit, 'cow_profile_edit'.tr(), () { Navigator.pop(context); _editCalfProfile(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.flag, 'Log Milestone', () { Navigator.pop(context);
                showCalfMilestones(context, calfId: widget.calfId, calfTag: tag)
                  .then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFFF59E0B)),
              const SizedBox(height: 8),
              _mOpt(Icons.swap_horiz, 'Log Movement', () { Navigator.pop(context);
                showMovementLog(context, cowId: widget.calfId, cowTag: tag, calfId: widget.calfId)
                  .then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFF059669)),
              const SizedBox(height: 8),
              _mOpt(Icons.domain, 'cow_profile_move_block'.tr(), () { Navigator.pop(context); _moveToBlockWithNote(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.medical_services, 'cow_profile_add_health'.tr(), () { Navigator.pop(context); _addHealthRecord(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.flag_outlined, 'cow_profile_report_issue'.tr(), () { Navigator.pop(context); _reportIssue(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.delete, 'cow_profile_delete'.tr(), () { Navigator.pop(context); _deleteCalfWithNote(); },
                color: const Color(0xFFEF4444)),
            ])),
            Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity,
              child: OutlinedButton(onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: context.borderColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: Text('common_cancel'.tr(), style: TextStyle(color: context.textSecondary,
                  fontWeight: FontWeight.w600, fontSize: _rf(14)))))),
          ]))));
  }

  Widget _mOpt(IconData ic, String lbl, VoidCallback fn, {Color color = const Color(0xFF3B82F6)}) =>
    Material(color: Colors.transparent, child: InkWell(onTap: fn, borderRadius: BorderRadius.circular(12),
      child: Container(padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: context.bgColor, borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor)),
        child: Row(children: [
          Container(width: 36, height: 36,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(ic, color: color, size: 18)),
          const SizedBox(width: 12),
          Expanded(child: Text(lbl,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w500, color: context.textPrimary))),
        ]))));
}

class _T {
  final String id, label;
  final IconData icon;
  const _T(this.id, this.label, this.icon);
}
