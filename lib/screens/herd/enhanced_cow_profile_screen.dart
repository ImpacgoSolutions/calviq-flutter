// lib/screens/herd/enhanced_cow_profile_screen.dart
//
// DAIRYPRO V2 — Enhanced Cow Profile (Slide 4 Complete)
// REPLACES: lib/screens/cow_profile_screen.dart
//
// 7 tabs: Overview · Herd · Repro · Milk · Health · Feed · Timeline
// Quick actions: Lifecycle · Repro · BCS · Move
// Menu: Edit | Lifecycle | Repro | BCS | Move | Block | Health | Report | Delete
//
// Uses:
//   CowApiService  — getCowFullProfile, getCowLineage, getReproductionHistory,
//                     getBcsHistory, getMovementHistory
//   CowProfileService — getCow (fallback), getBlocks, getMilkRecords,
//                        getHealthRecords(TAG), getFeedRecords
//   CowOperationService — moveCowToBlock(cowId, blockId), deleteCow, logOperationNote
//   Action sheets  — showLifecycleActions, showReproductionActions, showBcsScoring,
//                     showMovementLog

import 'package:dfms/models/cow_model.dart';
import 'package:dfms/screens/add_cow_screen.dart';
import 'package:dfms/screens/health/add_treatment_screen.dart';
import 'package:dfms/screens/health/report_issue_screen.dart';
import 'package:dfms/screens/herd/event_timeline_widget.dart';
import 'package:dfms/screens/herd/herd_action_sheets.dart';
import 'package:dfms/screens/herd/lifecycle_action_sheet.dart';
import 'package:dfms/screens/herd/repro_kpi_widget.dart';
import 'package:dfms/screens/herd/reproduction_action_sheet.dart';
import 'package:dfms/services/cow_api_service.dart';
import 'package:dfms/services/cow_operation_service.dart';
import 'package:dfms/services/cow_profile_service.dart';
import 'package:dfms/utils/constants.dart';
import 'package:dfms/widgets/note_dialog.dart';
import 'package:dfms/widgets/photo_capture_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';


class EnhancedCowProfileScreen extends StatefulWidget {
  final String cowId;

  const EnhancedCowProfileScreen({
    super.key,
    required this.cowId,
  });

  @override
  State<EnhancedCowProfileScreen> createState() =>
      _EnhancedCowProfileScreenState();
}

class _EnhancedCowProfileScreenState
    extends State<EnhancedCowProfileScreen> {
  // ─── data ───
  Map<String, dynamic>? _cow;
  bool _loading = true;
  final GlobalKey _pageKey = GlobalKey();

  // Existing tabs
  List<Map<String, dynamic>> _milkRecords = [];
  bool _milkLoading = true;
  List<Map<String, dynamic>> _healthRecords = [];
  bool _healthLoading = true;
  List<Map<String, dynamic>> _feedRecords = [];
  bool _feedLoading = true;
  List<Map<String, dynamic>> _blocks = [];

  // New V2 data
  Map<String, dynamic>? _lineage;
  List<ReproductionRecord> _reproHistory = [];
  bool _reproLoading = true;
  List<BcsRecord> _bcsHistory = [];
  bool _bcsLoading = true;
  List<Map<String, dynamic>> _movementHistory = [];
  bool _movementLoading = true;

  String _activeTab = 'overview';
  static const _tabs = [
    _Tab('overview', 'Overview', Icons.description),
    _Tab('herd', 'Herd', Icons.groups),
    _Tab('repro', 'Repro', Icons.favorite),
    _Tab('milk', 'Milk', Icons.water_drop),
    _Tab('health', 'Health', Icons.medical_services),
    _Tab('feed', 'Feed', Icons.restaurant),
    _Tab('timeline', 'Timeline', Icons.timeline),
  ];

  double _rf(double base) =>
      MediaQuery.of(context).size.width > 800 ? base * 1.1 : base;

  // ═══════════════ LIFECYCLE ═══════════════
  @override
  void initState() {
    super.initState();
    _fetchCow();
    _fetchBlocks();
  }

  Future<void> _fullRefresh() async {
    setState(() {
      _loading = true;
      _milkLoading = true;
      _healthLoading = true;
      _feedLoading = true;
      _reproLoading = true;
      _bcsLoading = true;
      _movementLoading = true;
    });
    await _fetchCow();
  }

  // ═══════════════ FETCHERS ═══════════════
  Future<void> _fetchCow() async {
    try {
      // Try V2 full-profile first
      CowData? full;
      try { full = await CowApiService.getCowFullProfile(widget.cowId); } catch (_) {}

      if (full != null) {
        if (mounted) setState(() { _cow = _cowDataToMap(full!); _loading = false; });
      } else {
        // Fallback to legacy endpoint
        final response = await CowProfileService.getCow(widget.cowId);
        final raw = response.containsKey('data')
            ? response['data'] as Map<String, dynamic>
            : response;
        if (mounted) setState(() { _cow = _parseLegacy(raw); _loading = false; });
      }
      // Fire all secondary fetches
      _fetchMilkRecords();
      _fetchHealthRecords();
      _fetchFeedRecords();
      _fetchLineage();
      _fetchReproHistory();
      _fetchBcsHistory();
      _fetchMovementHistory();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _cowDataToMap(CowData c) => {
    'id': c.id, 'tag': c.tagNumber, 'serial': c.serialNumber ?? 'N/A',
    'breed': c.breed, 'age': c.age != null ? '${c.age} years' : 'N/A',
    'status': c.status, 'block_id': c.blockId, 'block_name': c.blockName,
    'lactation': c.lactationCount, 'has_calf': c.hasCalf,
    'pregnancy_month': c.pregnancyMonth,
    'delivery_date': c.deliveryDate?.toIso8601String(),
    'expected_delivery_date': c.expectedDeliveryDate?.toIso8601String(),
    'insurance_purchase_date': c.insurancePurchaseDate?.toIso8601String(),
    'insurance_expiry_date': c.insuranceExpiryDate?.toIso8601String(),
    'claim_value': c.claimValue, 'premium_value': c.premiumValue,
    'notes': c.notes ?? '',
    'purchaseArea': c.purchaseArea ?? '',
    'sellerName': c.sellerName ?? '', 'sellerContact': c.sellerContact ?? '',
    'raw_purchase_date': c.purchaseDate,
    // V2 fields
    'dam_tag': c.damTag, 'sire_tag': c.sireTag, 'maternal_grandsire': c.maternalGrandsire,
    'eid_tag': c.eidTag, 'national_id': c.nationalId,
    'birth_date': c.birthDate?.toIso8601String(),
    'color_markings': c.colorMarkings,
    'current_bcs': c.currentBcs, 'last_bcs_date': c.lastBcsDate?.toIso8601String(),
    'current_weight_kg': c.currentWeightKg,
    'last_heat_date': c.lastHeatDate?.toIso8601String(),
    'last_service_date': c.lastServiceDate?.toIso8601String(),
    'last_service_bull': c.lastServiceBull, 'service_count': c.serviceCount,
    'pregnancy_confirmed': c.pregnancyConfirmed,
    'current_paddock': c.currentPaddock, 'current_shed': c.currentShed,
    'herd_group': c.herdGroup,
    'days_in_milk': c.daysInMilk, 'days_open': c.daysOpen,
    'days_to_calving': c.daysToCalving, 'age_months': c.ageMonths,
  };

  Map<String, dynamic> _parseLegacy(Map<String, dynamic> d) => {
    'id': d['id']?.toString() ?? '', 'tag': d['tag_number']?.toString() ?? 'N/A',
    'serial': d['serial_number']?.toString() ?? 'N/A',
    'breed': d['breed']?.toString() ?? 'N/A',
    'age': d['age'] != null ? '${d['age']} years' : 'N/A',
    'status': d['status']?.toString() ?? 'N/A',
    'block_id': d['block_id']?.toString() ?? '',
    'block_name': d['block_name']?.toString(),
    'lactation': d['lactation_count'] ?? 0,
    'has_calf': d['has_calf'] ?? false,
    'pregnancy_month': d['pregnancy_month']?.toString(),
    'delivery_date': d['delivery_date'],
    'expected_delivery_date': d['expected_delivery_date'],
    'insurance_purchase_date': d['insurance_purchase_date'],
    'insurance_expiry_date': d['insurance_expiry_date'],
    'claim_value': d['claim_value'], 'premium_value': d['premium_value'],
    'notes': d['notes']?.toString() ?? '',
    'purchaseArea': d['purchase_area']?.toString() ?? '',
    'sellerName': d['seller_name']?.toString() ?? '',
    'sellerContact': d['seller_contact']?.toString() ?? '',
    'raw_purchase_date': d['purchase_date'],
    'dam_tag': d['dam_tag'], 'sire_tag': d['sire_tag'],
    'maternal_grandsire': d['maternal_grandsire'],
    'eid_tag': d['eid_tag'], 'national_id': d['national_id'],
    'birth_date': d['birth_date'], 'color_markings': d['color_markings'],
    'current_bcs': d['current_bcs'], 'last_bcs_date': d['last_bcs_date'],
    'current_weight_kg': d['current_weight_kg'],
    'last_heat_date': d['last_heat_date'],
    'last_service_date': d['last_service_date'],
    'last_service_bull': d['last_service_bull'],
    'service_count': d['service_count'] ?? 0,
    'pregnancy_confirmed': d['pregnancy_confirmed'] ?? false,
    'current_paddock': d['current_paddock'], 'current_shed': d['current_shed'],
    'herd_group': d['herd_group'],
    'days_in_milk': d['days_in_milk'], 'days_open': d['days_open'],
    'days_to_calving': d['days_to_calving'], 'age_months': d['age_months'],
  };

  Future<void> _fetchBlocks() async {
    try { _blocks = await CowProfileService.getBlocks(); } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _fetchMilkRecords() async {
    try { _milkRecords = await CowProfileService.getMilkRecords(widget.cowId); } catch (_) {}
    if (mounted) setState(() => _milkLoading = false);
  }

  Future<void> _fetchHealthRecords() async {
    try {
      if (_cow != null) {
        // getHealthRecords takes TAG, not ID
        _healthRecords = await CowProfileService.getHealthRecords(_cow!['tag']);
      }
    } catch (_) {}
    if (mounted) setState(() => _healthLoading = false);
  }

  Future<void> _fetchFeedRecords() async {
    try { _feedRecords = await CowProfileService.getFeedRecords(widget.cowId); } catch (_) {}
    if (mounted) setState(() => _feedLoading = false);
  }

  Future<void> _fetchLineage() async {
    try { _lineage = await CowApiService.getCowLineage(widget.cowId); } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _fetchReproHistory() async {
    try { _reproHistory = await CowApiService.getReproductionHistory(widget.cowId); } catch (_) {}
    if (mounted) setState(() => _reproLoading = false);
  }

  Future<void> _fetchBcsHistory() async {
    try { _bcsHistory = await CowApiService.getBcsHistory(widget.cowId); } catch (_) {}
    if (mounted) setState(() => _bcsLoading = false);
  }

  Future<void> _fetchMovementHistory() async {
    try { _movementHistory = await CowApiService.getMovementHistory(widget.cowId); } catch (_) {}
    if (mounted) setState(() => _movementLoading = false);
  }

  // ─── helpers ───
  String _blockName(String? blockId) {
    if (_cow?['block_name'] != null) return _cow!['block_name'];
    if (blockId == null || blockId.isEmpty) return 'N/A';
    final b = _blocks.firstWhere((b) => b['id'] == blockId,
      orElse: () => <String, dynamic>{'block_name': 'Unknown'});
    return b['block_name'] ?? 'Unknown';
  }

  String _fmt(dynamic v) {
    if (v == null) return '—';
    try { return DateFormat('dd MMM yyyy').format(DateTime.parse(v.toString())); }
    catch (_) { return v.toString(); }
  }

  Color _statusColor(String s) {
    switch (s.toLowerCase()) {
      case 'lactating': return const Color(0xFF059669);
      case 'pregnant': return const Color(0xFF7C3AED);
      case 'dry': return const Color(0xFFF59E0B);
      case 'calf': return const Color(0xFF3B82F6);
      case 'sick': return const Color(0xFFDC2626);
      case 'open': return const Color(0xFF6B7280);
      default: return const Color(0xFF6B7280);
    }
  }

  Color _bcsColor(dynamic score) {
    final s = score is num ? score.toDouble() : double.tryParse(score?.toString() ?? '') ?? 3.0;
    if (s < 2.5) return const Color(0xFFDC2626);
    if (s > 4.0) return const Color(0xFFF59E0B);
    return const Color(0xFF059669);
  }

  // ═══════════════ BUILD ═══════════════
  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(child: RepaintBoundary(key: _pageKey, child: _loading
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
        : _cow == null
          ? Center(child: Text('Cow not found', style: TextStyle(color: AppColors.textSecondary)))
          : Column(children: [
              _buildAppBar(hp),
              const Divider(height: 1, color: Color(0xFFE7E5E4)),
              Expanded(child: RefreshIndicator(onRefresh: _fullRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _profileHeader(),
                    const SizedBox(height: 16),
                    _quickActions(),
                    const SizedBox(height: 16),
                    _tabBar(),
                    const SizedBox(height: 12),
                    _tabContent(),
                  ])))),
            ]))),
    );
  }

  // ─── app bar ───
  Widget _buildAppBar(double hp) => Container(color: Colors.white,
    padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
    child: Row(children: [
      SizedBox(width: 48, height: 48, child: IconButton(onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero)),
      Expanded(child: Center(child: Text(_cow?['tag'] ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w600, color: AppColors.textPrimary)))),
      SizedBox(width: 48, height: 48, child: IconButton(onPressed: _showMenuOptions,
        icon: const Icon(Icons.more_vert, size: 20), padding: EdgeInsets.zero)),
    ]));

  // ─── profile header ───
  Widget _profileHeader() {
    final status = _cow!['status']?.toString() ?? '';
    final sc = _statusColor(status);
    final tag = _cow!['tag']?.toString() ?? '';
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE7E5E4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 56, height: 56,
            decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Center(child: Text(
              tag.length > 4 ? tag.substring(tag.length - 4) : tag,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: sc)))),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tag,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            Text('${_cow!['breed']} • ${_cow!['serial'] ?? ''}',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: _rf(13), color: AppColors.textSecondary)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: sc.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Text(status,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: sc))),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _chip('Lactation', '${_cow!['lactation'] ?? 0}'),
          _chip('DIM', _cow!['days_in_milk']?.toString() ?? '—'),
          _chip('BCS', _cow!['current_bcs']?.toString() ?? '—'),
          _chip('Block', _blockName(_cow!['block_id'])),
        ]),
        // Lineage
        if (_lineage != null || _cow!['dam_tag'] != null || _cow!['sire_tag'] != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            if ((_lineage?['dam_tag'] ?? _cow!['dam_tag']) != null)
              _idChip('Dam', (_lineage?['dam_tag'] ?? _cow!['dam_tag']).toString()),
            if ((_lineage?['sire_tag'] ?? _cow!['sire_tag']) != null)
              _idChip('Sire', (_lineage?['sire_tag'] ?? _cow!['sire_tag']).toString()),
            if (_cow!['maternal_grandsire'] != null)
              _idChip('MGS', _cow!['maternal_grandsire'].toString()),
          ]),
        ],
        if (_cow!['eid_tag'] != null || _cow!['national_id'] != null) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 12, children: [
            if (_cow!['eid_tag'] != null) Text('EID: ${_cow!['eid_tag']}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
            if (_cow!['national_id'] != null) Text('NID: ${_cow!['national_id']}',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ]),
        ],
      ]));
  }

  Widget _chip(String label, String val) => Expanded(child: Column(children: [
    Text(val, style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
    Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
  ]));

  Widget _idChip(String label, String val) => Container(
    margin: const EdgeInsets.only(right: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(6)),
    child: Text('$label: $val', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B))));

  // ─── quick actions ───
  Widget _quickActions() => SingleChildScrollView(scrollDirection: Axis.horizontal,
    child: Row(children: [
      _qBtn('Lifecycle', Icons.sync_alt, const Color(0xFF059669), () async {
        final r = await showLifecycleActions(context,
          cowId: widget.cowId, cowTag: _cow!['tag'], currentStatus: _cow!['status']);
        if (r == true) _fullRefresh();
      }),
      _qBtn('Repro', Icons.favorite, const Color(0xFF7C3AED), () async {
        final r = await showReproductionActions(context,
          cowId: widget.cowId, cowTag: _cow!['tag']);
        if (r == true) _fullRefresh();
      }),
      _qBtn('BCS', Icons.analytics, const Color(0xFF3B82F6), () async {
        final r = await showBcsScoring(context,
          cowId: widget.cowId, cowTag: _cow!['tag']);
        if (r == true) _fullRefresh();
      }),
      _qBtn('Move', Icons.swap_horiz, const Color(0xFFF59E0B), () async {
        final r = await showMovementLog(context,
          cowId: widget.cowId, cowTag: _cow!['tag']);
        if (r == true) _fullRefresh();
      }),
    ]));

  Widget _qBtn(String lbl, IconData ic, Color c, VoidCallback fn) => GestureDetector(onTap: fn,
    child: Container(margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(ic, size: 16, color: c), const SizedBox(width: 6),
        Text(lbl, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c)),
      ])));

  // ─── tab bar ───
  Widget _tabBar() => SingleChildScrollView(scrollDirection: Axis.horizontal,
    child: Row(children: _tabs.map((t) {
      final on = _activeTab == t.id;
      return GestureDetector(onTap: () => setState(() => _activeTab = t.id),
        child: Container(margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? AppColors.primary : const Color(0xFFE2E8F0))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(t.icon, size: 14, color: on ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(t.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
              color: on ? Colors.white : AppColors.textSecondary)),
          ])));
    }).toList()));

  // ─── tab content ───
  Widget _tabContent() {
    switch (_activeTab) {
      case 'overview': return _overviewTab();
      case 'herd': return _herdTab();
      case 'repro': return _reproTab();
      case 'milk': return _milkTab();
      case 'health': return _healthTab();
      case 'feed': return _feedTab();
      case 'timeline': return EventTimelineWidget(cowId: widget.cowId);
      default: return const SizedBox();
    }
  }

  // ════════════ OVERVIEW ════════════
  Widget _overviewTab() => _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('Details', style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
    const SizedBox(height: 12),
    _row('Tag Number', _cow!['tag']),
    _row('Serial Number', _cow!['serial']),
    _row('Breed', _cow!['breed']),
    _row('Age', _cow!['age_months'] != null ? '${_cow!['age_months']} months' : _cow!['age']),
    _row('Lactation Count', '${_cow!['lactation']}'),
    _row('Block', _blockName(_cow!['block_id'])),
    _row('Paddock', _cow!['current_paddock']),
    _row('Herd Group', _cow!['herd_group']),
    if (_cow!['pregnancy_month'] != null) _row('Pregnancy', _cow!['pregnancy_month']),
    if (_cow!['delivery_date'] != null) _row('Last Calving', _fmt(_cow!['delivery_date'])),
    if (_cow!['expected_delivery_date'] != null) _row('Expected Calving', _fmt(_cow!['expected_delivery_date'])),
    if (_cow!['days_in_milk'] != null) _row('Days In Milk', '${_cow!['days_in_milk']}'),
    if (_cow!['days_open'] != null) _row('Days Open', '${_cow!['days_open']}'),
    if (_cow!['days_to_calving'] != null) _row('Days To Calving', '${_cow!['days_to_calving']}'),
    if (_cow!['current_weight_kg'] != null) _row('Weight', '${_cow!['current_weight_kg']} kg'),
    if (_cow!['color_markings'] != null) _row('Markings', _cow!['color_markings']),
    if (_cow!['notes'] != null && _cow!['notes'].toString().isNotEmpty) ...[
      const Divider(height: 24),
      Text('Notes', style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      Text(_cow!['notes'].toString(), style: TextStyle(fontSize: _rf(13), color: AppColors.textSecondary)),
    ],
    if (_cow!['insurance_purchase_date'] != null || _cow!['insurance_expiry_date'] != null) ...[
      const Divider(height: 24),
      Text('Insurance', style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      if (_cow!['insurance_purchase_date'] != null) _row('Purchased', _fmt(_cow!['insurance_purchase_date'])),
      if (_cow!['insurance_expiry_date'] != null) _row('Expires', _fmt(_cow!['insurance_expiry_date'])),
      if (_cow!['claim_value'] != null) _row('Claim Value', '₹${_cow!['claim_value']}'),
      if (_cow!['premium_value'] != null) _row('Premium', '₹${_cow!['premium_value']}'),
    ],
    if (_cow!['purchaseArea'] != null && _cow!['purchaseArea'].toString().isNotEmpty) ...[
      const Divider(height: 24),
      Text('Purchase', style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
      const SizedBox(height: 6),
      if (_cow!['raw_purchase_date'] != null) _row('Date', _fmt(_cow!['raw_purchase_date'])),
      _row('Area', _cow!['purchaseArea']),
      if (_cow!['sellerName'].toString().isNotEmpty) _row('Seller', _cow!['sellerName']),
      if (_cow!['sellerContact'].toString().isNotEmpty) _row('Contact', _cow!['sellerContact']),
    ],
    const Divider(height: 24),
    PhotoCaptureWidget(recordType: 'cows', recordId: widget.cowId),
  ]));

  // ════════════ HERD ════════════
  Widget _herdTab() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    _section('Lineage / Pedigree', [
      _row('Dam (Mother)', _lineage?['dam_tag']?.toString() ?? _cow!['dam_tag']?.toString()),
      _row('Sire (Father)', _lineage?['sire_tag']?.toString() ?? _cow!['sire_tag']?.toString()),
      if (_cow!['maternal_grandsire'] != null) _row('Maternal Grandsire', _cow!['maternal_grandsire']),
      if (_lineage != null && _lineage!['offspring'] is List)
        Padding(padding: const EdgeInsets.only(top: 8),
          child: Text('Offspring: ${(_lineage!['offspring'] as List).length}',
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)))),
    ]),
    const SizedBox(height: 12),
    _section('Location & Movement', [
      _row('Paddock', _cow!['current_paddock']),
      _row('Shed', _cow!['current_shed']),
      _row('Block', _blockName(_cow!['block_id'])),
      _row('Herd Group', _cow!['herd_group']),
    ]),
    const SizedBox(height: 12),
    _section('Identification', [
      _row('Tag', _cow!['tag']),
      if (_cow!['eid_tag'] != null) _row('EID Tag', _cow!['eid_tag']),
      if (_cow!['national_id'] != null) _row('National ID', _cow!['national_id']),
      if (_cow!['current_weight_kg'] != null) _row('Current Weight', '${_cow!['current_weight_kg']} kg'),
      if (_cow!['birth_date'] != null) _row('Birth Date', _fmt(_cow!['birth_date'])),
      if (_cow!['color_markings'] != null) _row('Markings', _cow!['color_markings']),
    ]),
    const SizedBox(height: 12),
    // Movement history
    _movementLoading
      ? const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
      : _movementHistory.isEmpty ? const SizedBox()
        : _section('Recent Movements (${_movementHistory.length})',
            _movementHistory.take(10).map((m) => Padding(padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                const Icon(Icons.swap_horiz, size: 14, color: Color(0xFF14B8A6)),
                const SizedBox(width: 8),
                Expanded(child: Text('→ ${m['to_paddock'] ?? m['to_shed'] ?? m['to_block'] ?? 'Unknown'}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)))),
                Text(_fmt(m['movement_date'] ?? m['created_at']),
                  style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
              ]))).toList()),
  ]);

  // ════════════ REPRO ════════════
  Widget _reproTab() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const ReproKpiWidget(),
    const SizedBox(height: 16),
    _section('Reproduction Status', [
      _row('Last Heat', _fmt(_cow!['last_heat_date'])),
      _row('Last Service', _fmt(_cow!['last_service_date'])),
      _row('Service Bull', _cow!['last_service_bull']),
      _row('Service Count', '${_cow!['service_count'] ?? 0}'),
      _row('Pregnant', _cow!['pregnancy_confirmed'] == true ? 'Yes' : 'No'),
      if (_cow!['pregnancy_month'] != null) _row('Pregnancy Month', _cow!['pregnancy_month']),
      if (_cow!['expected_delivery_date'] != null) _row('Expected Calving', _fmt(_cow!['expected_delivery_date'])),
      if (_cow!['days_open'] != null) _row('Days Open', '${_cow!['days_open']}'),
    ]),
    const SizedBox(height: 12),
    _reproLoading
      ? const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
      : _reproHistory.isEmpty ? _empty('No reproduction records yet')
        : _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Reproduction History (${_reproHistory.length})',
              style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 12),
            ..._reproHistory.take(20).map(_reproRow),
          ])),
    const SizedBox(height: 12),
    _bcsSection(),
  ]);

  Widget _reproRow(ReproductionRecord r) {
    final c = r.recordType == 'heat_detection' ? const Color(0xFFEF4444)
        : r.recordType.contains('service') ? const Color(0xFF3B82F6)
        : r.recordType.contains('pregnancy') ? const Color(0xFF7C3AED)
        : r.recordType == 'calving' ? const Color(0xFF059669) : const Color(0xFF6B7280);
    return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.recordType.replaceAll('_', ' ').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c)),
          if (r.bullCode != null) Text('Bull: ${r.bullCode}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          if (r.technician != null) Text('Tech: ${r.technician}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          if (r.pregResult != null) Text('Result: ${r.pregResult}', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        ])),
        Text(DateFormat('dd MMM yy').format(r.eventDate), style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
      ]));
  }

  Widget _bcsSection() => _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('Body Condition Score', style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
    const SizedBox(height: 8),
    if (_cow!['current_bcs'] != null) ...[
      Row(children: [
        Text(_cow!['current_bcs'].toString(),
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: _bcsColor(_cow!['current_bcs']))),
        const Text(' / 5.0', style: TextStyle(fontSize: 16, color: Color(0xFF9CA3AF))),
        const Spacer(),
        if (_cow!['last_bcs_date'] != null) Text('as of ${_fmt(_cow!['last_bcs_date'])}',
          style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
      ]),
      const SizedBox(height: 8),
    ],
    if (_bcsLoading)
      const Center(child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator()))
    else if (_bcsHistory.isEmpty)
      Text('No BCS history', style: TextStyle(color: AppColors.textSecondary, fontSize: 13))
    else ...[
      SizedBox(height: 60, child: Row(crossAxisAlignment: CrossAxisAlignment.end,
        children: _bcsHistory.take(12).toList().reversed.map((b) {
          final pct = (b.bcsScore - 1) / 4;
          return Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(b.bcsScore.toStringAsFixed(1), style: const TextStyle(fontSize: 8, color: Color(0xFF9CA3AF))),
              Container(height: 40 * pct + 4,
                decoration: BoxDecoration(color: _bcsColor(b.bcsScore), borderRadius: BorderRadius.circular(2))),
            ])));
        }).toList())),
      const SizedBox(height: 4),
      Text('Last ${_bcsHistory.take(12).length} scores', style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
    ],
  ]));

  // ════════════ MILK ════════════
  Widget _milkTab() {
    if (_milkLoading) return _loader();
    if (_milkRecords.isEmpty) return _empty('No milk records found');
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Milk Records (${_milkRecords.length})',
        style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      const SizedBox(height: 12),
      ..._milkRecords.take(20).map((r) {
        final morning = r['morning'] ?? r['morning_quantity'] ?? 0;
        final evening = r['evening'] ?? r['evening_quantity'] ?? 0;
        final total = (morning is num ? morning : 0) + (evening is num ? evening : 0);
        return Container(margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            const Icon(Icons.water_drop, size: 16, color: Color(0xFF3B82F6)),
            const SizedBox(width: 8),
            Expanded(child: Text(_fmt(r['entry_date'] ?? r['date']),
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)))),
            Text('AM: ${morning}L', style: const TextStyle(fontSize: 12, color: Color(0xFF059669))),
            const SizedBox(width: 8),
            Text('PM: ${evening}L', style: const TextStyle(fontSize: 12, color: Color(0xFF3B82F6))),
            const SizedBox(width: 8),
            Text('${total}L', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          ]));
      }),
    ]));
  }

  // ════════════ HEALTH ════════════
  Widget _healthTab() {
    if (_healthLoading) return _loader();
    if (_healthRecords.isEmpty) return _empty('No health records found');
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Health Records (${_healthRecords.length})',
        style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      const SizedBox(height: 12),
      ..._healthRecords.take(20).map((r) => Container(
        margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          const Icon(Icons.medical_services, size: 16, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r['diagnosis']?.toString() ?? 'Treatment',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
            Text(r['medication_name']?.toString() ?? '',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          ])),
          Text(_fmt(r['treatment_date']), style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF))),
        ]))),
    ]));
  }

  // ════════════ FEED ════════════
  Widget _feedTab() {
    if (_feedLoading) return _loader();
    if (_feedRecords.isEmpty) return _empty('No feed records found');
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Feed Records (${_feedRecords.length})',
        style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      const SizedBox(height: 12),
      ..._feedRecords.take(20).map((r) => Container(
        margin: const EdgeInsets.only(bottom: 6), padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          const Icon(Icons.restaurant, size: 16, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(child: Text(r['feed_type']?.toString() ?? r['item_name']?.toString() ?? 'Feed',
            style: const TextStyle(fontSize: 13, color: Color(0xFF1E293B)))),
          Text('${r['quantity'] ?? r['amount'] ?? ''}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ]))),
    ]));
  }

  // ════════════ SHARED WIDGETS ════════════
  Widget _card(Widget child) => Container(padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE7E5E4))), child: child);

  Widget _section(String title, List<Widget> children) => _card(Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text(title, style: TextStyle(fontSize: _rf(15), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      const SizedBox(height: 10), ...children]));

  Widget _row(String label, dynamic value) {
    final v = value?.toString() ?? '—';
    return Padding(padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        SizedBox(width: 130, child: Text(label, style: TextStyle(fontSize: _rf(13), color: AppColors.textSecondary))),
        Expanded(child: Text(v == 'null' || v.isEmpty ? '—' : v,
          style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
      ]));
  }

  Widget _empty(String msg) => Container(padding: const EdgeInsets.all(30),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE7E5E4))),
    child: Center(child: Text(msg, style: TextStyle(color: AppColors.textSecondary, fontSize: _rf(14)))));

  Widget _loader() => const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()));

  // ════════════ EXISTING ACTIONS (preserved exactly) ════════════

  void _editCowProfile() {
    if (_cow == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) =>
      AddCowScreen(cowData: _cow, isEditMode: true)));
  }

  void _deleteCowWithNote() {
    showDialog(context: context, builder: (ctx) => NoteDialog(
      title: 'Delete Cow', action: 'Delete', cowTag: _cow?['tag'] ?? '',
      onConfirm: (note) async {
        Navigator.pop(ctx);
        try {
          if (note.isNotEmpty) {
            await CowOperationService.logOperationNote({
              'cow_id': widget.cowId, 'cow_tag': _cow!['tag'],
              'action': 'delete', 'note': note,
            });
          }
          await CowOperationService.deleteCow(widget.cowId);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Cow deleted'), backgroundColor: Color(0xFF10B981)));
            context.pop();
          }
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: const Color(0xFFDC2626)));
        }
      }));
  }

  void _moveToBlockWithNote() {
    if (_blocks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No blocks loaded')));
      return;
    }
    showDialog(context: context, builder: (ctx) {
      String? selectedBlock;
      return StatefulBuilder(builder: (ctx, setDlg) => AlertDialog(
        title: const Text('Move to Block'),
        content: DropdownButtonFormField<String>(
          value: selectedBlock, hint: const Text('Select block'),
          items: _blocks.map((b) => DropdownMenuItem(
            value: b['id']?.toString(), child: Text(b['block_name'] ?? 'Unknown'))).toList(),
          onChanged: (v) => setDlg(() => selectedBlock = v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: selectedBlock == null ? null : () async {
              Navigator.pop(ctx);
              try {
                // moveCowToBlock takes exactly 2 positional params: cowId, blockId
                await CowOperationService.moveCowToBlock(widget.cowId, selectedBlock!);
                _fullRefresh();
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Moved successfully'), backgroundColor: Color(0xFF10B981)));
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Failed: $e'), backgroundColor: const Color(0xFFDC2626)));
              }
            },
            child: const Text('Move')),
        ]));
    });
  }

  // AddTreatmentScreen() — no params for cow profile (matches existing code)
  void _addHealthRecord() {
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => AddTreatmentScreen())).then((added) {
        if (added == true) _fetchHealthRecords();
      });
  }

  // ReportIssueScreen() — no params (matches existing code)
  void _reportIssue() {
    Navigator.push(context,
      MaterialPageRoute(builder: (_) => ReportIssueScreen()));
  }

  // ════════════ MENU ════════════
  void _showMenuOptions() {
    showModalBottomSheet(context: context, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.65, minChildSize: 0.3, maxChildSize: 0.9,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(borderRadius: BorderRadius.vertical(top: Radius.circular(20)), color: Colors.white),
          child: Column(children: [
            Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 8, bottom: 16),
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
            Text('Cow Options', style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w700, color: const Color(0xFF1E293B))),
            const SizedBox(height: 4),
            Text('Actions for ${_cow?['tag'] ?? 'Cow'}',
              style: TextStyle(fontSize: _rf(14), color: const Color(0xFF64748B))),
            const SizedBox(height: 20),
            Expanded(child: ListView(controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20), children: [
              _mOpt(Icons.edit, 'Edit Profile', () { Navigator.pop(context); _editCowProfile(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.sync_alt, 'Lifecycle Event', () { Navigator.pop(context);
                showLifecycleActions(context, cowId: widget.cowId, cowTag: _cow!['tag'],
                  currentStatus: _cow!['status']).then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFF059669)),
              const SizedBox(height: 8),
              _mOpt(Icons.favorite, 'Reproduction Event', () { Navigator.pop(context);
                showReproductionActions(context, cowId: widget.cowId,
                  cowTag: _cow!['tag']).then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFF7C3AED)),
              const SizedBox(height: 8),
              _mOpt(Icons.analytics, 'BCS Scoring', () { Navigator.pop(context);
                showBcsScoring(context, cowId: widget.cowId,
                  cowTag: _cow!['tag']).then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFF3B82F6)),
              const SizedBox(height: 8),
              _mOpt(Icons.swap_horiz, 'Log Movement', () { Navigator.pop(context);
                showMovementLog(context, cowId: widget.cowId,
                  cowTag: _cow!['tag']).then((r) { if (r == true) _fullRefresh(); });
              }, color: const Color(0xFFF59E0B)),
              const SizedBox(height: 8),
              _mOpt(Icons.domain, 'Move to Block', () { Navigator.pop(context); _moveToBlockWithNote(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.medical_services, 'Add Health Record', () { Navigator.pop(context); _addHealthRecord(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.flag, 'Report Issue', () { Navigator.pop(context); _reportIssue(); }),
              const SizedBox(height: 8),
              _mOpt(Icons.delete, 'Delete Cow', () { Navigator.pop(context); _deleteCowWithNote(); },
                color: const Color(0xFFEF4444)),
            ])),
            Padding(padding: const EdgeInsets.all(20), child: SizedBox(width: double.infinity,
              child: OutlinedButton(onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: Text('Cancel', style: TextStyle(color: const Color(0xFF64748B),
                  fontWeight: FontWeight.w600, fontSize: _rf(14)))))),
          ]))));
  }

  Widget _mOpt(IconData ic, String lbl, VoidCallback fn, {Color color = const Color(0xFF3B82F6)}) =>
    Material(color: Colors.transparent, child: InkWell(onTap: fn, borderRadius: BorderRadius.circular(12),
      child: Container(padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0))),
        child: Row(children: [
          Container(width: 36, height: 36,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
            child: Icon(ic, color: color, size: 18)),
          const SizedBox(width: 12),
          Text(lbl, style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
        ]))));

}

class _Tab {
  final String id, label;
  final IconData icon;
  const _Tab(this.id, this.label, this.icon);
}