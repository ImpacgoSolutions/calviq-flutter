// lib/screens/herd/herd_dashboard_screen.dart
//
// DAIRYPRO V2 — Herd Group Dashboard (Slide 4: Herd Grouping & Batching)
// Shows milking/dry/pregnant/heifers/calves/sick/open counts as tappable cards.
// Tap group → filtered cow list. Batch move action.
//
// Uses: CowApiService.getHerdGroupCounts, getCowsByGroup, getPaddocks
//       CowOperationService.batchMoveGroup

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../models/cow_model.dart';
import '../../services/cow_api_service.dart';
import '../../services/cow_operation_service.dart';
import '../../services/paginated_list_controller.dart';
import '../../utils/constants.dart';
import 'package:calviq/utils/app_theme.dart';

class HerdDashboardScreen extends StatefulWidget {
  const HerdDashboardScreen({super.key});
  @override
  State<HerdDashboardScreen> createState() => _HerdDashboardScreenState();
}

class _HerdDashboardScreenState extends State<HerdDashboardScreen> {
  Map<String, int> _counts = {};
  bool _loading = true;
  String? _selectedGroup;
  /// Cows of the selected group, loaded 50 at a time (one controller per
  /// selected group; recreated when the group changes).
  PaginatedListController? _groupList;

  /// Group size for the header / batch-move texts: exact server total
  /// (include_total) — the batch move acts on the whole group server-side.
  int get _groupTotal => _groupList?.total ?? 0;

  List<_G> get _groups => [
    _G('milking', 'herd_milking', Icons.water_drop, const Color(0xFF059669), context.successBorderColor),
    _G('dry', 'herd_dry', Icons.wb_sunny, const Color(0xFFF59E0B), context.warningBgColor),
    _G('pregnant', 'herd_pregnant', Icons.favorite, const Color(0xFF7C3AED), context.purpleBgColor),
    _G('heifers', 'herd_heifers', Icons.cruelty_free, const Color(0xFF0EA5E9), context.skyBgColor),
    _G('calves', 'herd_calves', Icons.child_care, const Color(0xFFEC4899), context.pinkBgColor),
    _G('sick', 'herd_sick', Icons.medical_services, const Color(0xFFDC2626), context.errorBgColor),
    _G('open', 'herd_open', Icons.radio_button_unchecked, const Color(0xFF6B7280), context.neutralBgColor),
  ];

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  @override
  void dispose() {
    _groupList?.dispose();
    super.dispose();
  }

  void _onGroupListChanged() {
    if (mounted) setState(() {});
  }

  void _closeGroup() {
    _groupList?.removeListener(_onGroupListChanged);
    _groupList?.dispose();
    _groupList = null;
    _selectedGroup = null;
  }

  Future<void> _loadCounts() async {
    setState(() => _loading = true);
    try {
      final counts = await CowApiService.getHerdGroupCounts();
      if (mounted) setState(() { _counts = counts; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectGroup(String key) async {
    if (_selectedGroup == key) {
      setState(_closeGroup);
      return;
    }
    final group = HerdGroup.values.firstWhere((g) => g.apiKey == key);
    final list = PaginatedListController(
      endpoint: CowApiService.herdGroupCowsEndpoint(group),
      pageSize: 50,
      includeTotal: true,
    )..addListener(_onGroupListChanged);
    setState(() {
      _closeGroup();
      _selectedGroup = key;
      _groupList = list;
    });
    await list.refresh();
  }

  Future<void> _onRefresh() async {
    await Future.wait([
      _loadCounts(),
      if (_groupList != null) _groupList!.refresh(),
    ]);
  }

  Future<void> _showBatchMove() async {
    if (_selectedGroup == null || _groupTotal == 0) return;
    List<Map<String, dynamic>> paddocks = [];
    try { paddocks = await CowApiService.getPaddocks(); } catch (_) {}
    if (!mounted) return;

    String? target;
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: context.borderColor, borderRadius: BorderRadius.circular(2)))),
          Text('herd_batch_move'.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
          Text('herd_confirm_move_body'.tr(args: [_groupTotal.toString()]), textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: context.textSecondary)),
          const SizedBox(height: 20),
          if (paddocks.isEmpty)
            Text('herd_no_paddocks'.tr(), style: TextStyle(color: context.textSecondary))
          else
            Wrap(spacing: 8, runSpacing: 8, children: paddocks.map((p) {
              final name = p['name']?.toString() ?? '';
              final sel = target == name;
              return GestureDetector(
                onTap: () => setSt(() => target = sel ? null : name),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFF166534) : context.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: sel ? const Color(0xFF166534) : context.borderColor)),
                  child: Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: sel ? Colors.white : context.textPrimary)),
                ),
              );
            }).toList()),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: target == null ? null : () async {
              final confirmed = await showDialog<bool>(
                context: ctx,
                builder: (dlg) => AlertDialog(
                  title: Text('herd_confirm_move_title'.tr()),
                  content: Text('herd_confirm_move_body'.tr(args: [_groupTotal.toString()])),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(dlg, false), child: Text('common_cancel'.tr())),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(dlg, true),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166634)),
                      child: Text('common_move'.tr(), style: const TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
              if (confirmed == true && ctx.mounted) Navigator.pop(ctx, target);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166634), foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: Text('herd_move_all'.tr(args: [_groupTotal.toString()]), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 16),
        ]),
      )),
    );

    if (result != null && result.isNotEmpty) {
      try {
        final moved = await CowOperationService.batchMoveGroup(
          groupType: _selectedGroup!, targetPaddock: result);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('herd_moved_success'.tr(args: [moved.toString(), result])), backgroundColor: const Color(0xFF10B981)));
          _loadCounts();
          _groupList?.refresh();
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('herd_move_failed'.tr()), backgroundColor: const Color(0xFFDC2626)));
      }
    }
  }

  double _rf(double base) {
    if (MediaQuery.of(context).size.width > 800) return base * 1.1;
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final total = _counts.values.fold<int>(0, (a, b) => a + b);

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        // App bar
        Container(
          color: context.cardColor,
          padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
          child: Row(children: [
            SizedBox(width: 48, height: 48, child: IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero)),
            Expanded(child: Center(child: Text('herd_title'.tr(),
              style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w600, color: context.textPrimary)))),
            const SizedBox(width: 48, height: 48),
          ]),
        ),
        Divider(height: 1, color: context.dividerColor),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
          : RefreshIndicator(
              onRefresh: _onRefresh,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) => _groupList?.onScroll(n) ?? false,
                child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                SliverPadding(
                padding: EdgeInsets.fromLTRB(hp, 16, hp, 0),
                sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Total herd
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.borderColor)),
                    child: Column(children: [
                      Text('herd_total'.tr(), style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: context.textSecondary)),
                      const SizedBox(height: 4),
                      Text('$total', style: TextStyle(fontSize: _rf(36), fontWeight: FontWeight.w700, color: context.textPrimary)),
                      Text('common_animals'.tr(), style: TextStyle(fontSize: _rf(13), color: context.textSecondary)),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  // Group cards
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, childAspectRatio: 1.5, crossAxisSpacing: 12, mainAxisSpacing: 12),
                    itemCount: _groups.length,
                    itemBuilder: (context, i) {
                      final g = _groups[i];
                      final count = _counts[g.key] ?? 0;
                      final sel = _selectedGroup == g.key;
                      return GestureDetector(
                        onTap: () => _selectGroup(g.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: sel ? g.color.withOpacity(0.1) : context.cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: sel ? g.color : context.borderColor, width: sel ? 2 : 1)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Container(width: 36, height: 36,
                                decoration: BoxDecoration(color: g.bgColor, borderRadius: BorderRadius.circular(8)),
                                child: Icon(g.icon, color: g.color, size: 18)),
                              Text('$count', style: TextStyle(fontSize: _rf(24), fontWeight: FontWeight.w700, color: context.textPrimary)),
                            ]),
                            Text(g.label.tr(), style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: context.textSecondary)),
                          ]),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  // Selected group list
                  if (_selectedGroup != null) ...[
                    Row(children: [
                      Expanded(
                        child: Text('${_groups.firstWhere((g) => g.key == _selectedGroup).label.tr()} ($_groupTotal)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: _rf(16), fontWeight: FontWeight.w700, color: context.textPrimary)),
                      ),
                      Row(children: [
                        if (_groupTotal > 1)
                          TextButton.icon(onPressed: _showBatchMove,
                            icon: const Icon(Icons.drive_file_move, size: 16),
                            label: Text('herd_batch_move'.tr()),
                            style: TextButton.styleFrom(foregroundColor: AppColors.primary)),
                        TextButton(
                          onPressed: () => setState(_closeGroup),
                          child: Text('common_close'.tr(), style: TextStyle(fontSize: _rf(13), color: context.textSecondary))),
                      ]),
                    ]),
                    const SizedBox(height: 8),
                    if (_groupList == null || _groupList!.isLoading || !_groupList!.hasStarted)
                      const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                    else if (_groupList!.items.isEmpty)
                      Container(padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12)),
                        child: Center(child: Text('herd_no_animals_group'.tr(), style: TextStyle(color: context.textSecondary)))),
                  ],
                ]),
                ),
                ),
                // Selected group's cows — built lazily, 50 per page
                if (_groupList != null && !_groupList!.isLoading && _groupList!.items.isNotEmpty) ...[
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: hp),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => _buildCowTile(_cowFromRow(_groupList!.items[i])),
                        childCount: _groupList!.items.length,
                      ),
                    ),
                  ),
                  if (_groupList!.hasNext || _groupList!.hasError)
                    SliverToBoxAdapter(child: _buildGroupListFooter()),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],
                ),
              ),
            ),
        ),
      ])),
    );
  }

  /// Calves come from /calves (calf shape), other groups from cow_full_profile.
  CowData _cowFromRow(Map<String, dynamic> row) =>
      _selectedGroup == HerdGroup.calves.apiKey ? CowData.fromCalfJson(row) : CowData.fromJson(row);

  /// Spinner while the next page loads; a retry link if it failed.
  Widget _buildGroupListFooter() {
    final list = _groupList!;
    if (list.hasError) {
      return Center(
        child: TextButton.icon(
          onPressed: list.retry,
          icon: const Icon(Icons.refresh, size: 18),
          label: Text('common_retry'.tr()),
        ),
      );
    }
    // Fill the screen if the first page is shorter than the viewport.
    WidgetsBinding.instance.addPostFrameCallback((_) => _groupList?.loadMore());
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 16),
      child: Center(child: SizedBox(width: 22, height: 22,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF166634)))),
    );
  }

  Widget _buildCowTile(CowData cow) => GestureDetector(
    onTap: () => cow.isCalf ? context.push('/calf/${cow.id}') : context.push('/cow/${cow.id}'),
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor)),
      child: Row(children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: cow.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
          child: Center(child: Text(
            cow.tagNumber.length > 3 ? cow.tagNumber.substring(cow.tagNumber.length - 3) : cow.tagNumber,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cow.statusColor)))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(cow.tagNumber, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
          Text('${cow.breed} • ${cow.parityLabel}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: _rf(12), color: context.textSecondary)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: cow.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(cow.status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cow.statusColor))),
        const SizedBox(width: 4),
        Icon(Icons.chevron_right, size: 18, color: context.textSecondary),
      ]),
    ),
  );
}

class _G {
  final String key, label;
  final IconData icon;
  final Color color, bgColor;
  const _G(this.key, this.label, this.icon, this.color, this.bgColor);
}
