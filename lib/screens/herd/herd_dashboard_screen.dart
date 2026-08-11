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
import '../../models/cow_model.dart';
import '../../services/cow_api_service.dart';
import '../../services/cow_operation_service.dart';
import '../../utils/constants.dart';

class HerdDashboardScreen extends StatefulWidget {
  const HerdDashboardScreen({super.key});
  @override
  State<HerdDashboardScreen> createState() => _HerdDashboardScreenState();
}

class _HerdDashboardScreenState extends State<HerdDashboardScreen> {
  Map<String, int> _counts = {};
  bool _loading = true;
  String? _selectedGroup;
  List<CowData> _groupCows = [];
  bool _loadingCows = false;

  static const _groups = <_G>[
    _G('milking', 'Milking', Icons.water_drop, Color(0xFF059669), Color(0xFFDCFCE7)),
    _G('dry', 'Dry', Icons.wb_sunny, Color(0xFFF59E0B), Color(0xFFFEF3C7)),
    _G('pregnant', 'Pregnant', Icons.favorite, Color(0xFF7C3AED), Color(0xFFEDE9FE)),
    _G('heifers', 'Heifers', Icons.cruelty_free, Color(0xFF0EA5E9), Color(0xFFE0F2FE)),
    _G('calves', 'Calves', Icons.child_care, Color(0xFFEC4899), Color(0xFFFCE7F3)),
    _G('sick', 'Sick', Icons.medical_services, Color(0xFFDC2626), Color(0xFFFEE2E2)),
    _G('open', 'Open', Icons.radio_button_unchecked, Color(0xFF6B7280), Color(0xFFF3F4F6)),
  ];

  @override
  void initState() {
    super.initState();
    _loadCounts();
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
      setState(() { _selectedGroup = null; _groupCows = []; });
      return;
    }
    setState(() { _selectedGroup = key; _loadingCows = true; });
    try {
      final group = HerdGroup.values.firstWhere((g) => g.apiKey == key);
      final cows = await CowApiService.getCowsByGroup(group);
      if (mounted) setState(() { _groupCows = cows; _loadingCows = false; });
    } catch (e) {
      if (mounted) setState(() { _loadingCows = false; });
    }
  }

  Future<void> _showBatchMove() async {
    if (_selectedGroup == null || _groupCows.isEmpty) return;
    List<Map<String, dynamic>> paddocks = [];
    try { paddocks = await CowApiService.getPaddocks(); } catch (_) {}
    if (!mounted) return;

    String? target;
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSt) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2)))),
          Text('Batch Move: ${_groups.firstWhere((g) => g.key == _selectedGroup).label}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
          Text('Move all ${_groupCows.length} animals', textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF64748B))),
          const SizedBox(height: 20),
          if (paddocks.isEmpty)
            const Text('No paddocks found', style: TextStyle(color: Color(0xFF9CA3AF)))
          else
            Wrap(spacing: 8, runSpacing: 8, children: paddocks.map((p) {
              final name = p['name']?.toString() ?? '';
              final sel = target == name;
              return GestureDetector(
                onTap: () => setSt(() => target = sel ? null : name),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel ? const Color(0xFF166534) : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: sel ? const Color(0xFF166534) : const Color(0xFFE2E8F0))),
                  child: Text(name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                    color: sel ? Colors.white : AppColors.textPrimary)),
                ),
              );
            }).toList()),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: target == null ? null : () async {
              final confirmed = await showDialog<bool>(
                context: ctx,
                builder: (dlg) => AlertDialog(
                  title: const Text('Confirm Batch Move'),
                  content: Text('Move ${_groupCows.length} animal${_groupCows.length == 1 ? '' : 's'} to "$target"? This cannot be undone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(dlg, false), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(dlg, true),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534)),
                      child: const Text('Move', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              );
              if (confirmed == true && ctx.mounted) Navigator.pop(ctx, target);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF166534), foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: Text('Move ${_groupCows.length} Animals', style: const TextStyle(fontWeight: FontWeight.w600)),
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
            content: Text('$moved animals moved to $result'), backgroundColor: const Color(0xFF10B981)));
          _loadCounts();
          _selectGroup(_selectedGroup!);
        }
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed: $e'), backgroundColor: const Color(0xFFDC2626)));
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
      backgroundColor: AppColors.background,
      body: SafeArea(child: Column(children: [
        // App bar
        Container(
          color: Colors.white,
          padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
          child: Row(children: [
            SizedBox(width: 48, height: 48, child: IconButton(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero)),
            Expanded(child: Center(child: Text('Herd Groups',
              style: TextStyle(fontSize: _rf(18), fontWeight: FontWeight.w600, color: AppColors.textPrimary)))),
            SizedBox(width: 48, height: 48, child: IconButton(
              onPressed: _loadCounts,
              icon: const Icon(Icons.refresh, size: 20), padding: EdgeInsets.zero)),
          ]),
        ),
        const Divider(height: 1, color: Color(0xFFE7E5E4)),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
          : RefreshIndicator(
              onRefresh: _loadCounts,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: hp, vertical: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Total herd
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE7E5E4))),
                    child: Column(children: [
                      Text('Total Herd', style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Text('$total', style: TextStyle(fontSize: _rf(36), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      Text('animals', style: TextStyle(fontSize: _rf(13), color: AppColors.textSecondary)),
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
                            color: sel ? g.color.withOpacity(0.1) : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: sel ? g.color : const Color(0xFFE7E5E4), width: sel ? 2 : 1)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                              Container(width: 36, height: 36,
                                decoration: BoxDecoration(color: g.bgColor, borderRadius: BorderRadius.circular(8)),
                                child: Icon(g.icon, color: g.color, size: 18)),
                              Text('$count', style: TextStyle(fontSize: _rf(24), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                            ]),
                            Text(g.label, style: TextStyle(fontSize: _rf(13), fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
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
                        child: Text('${_groups.firstWhere((g) => g.key == _selectedGroup).label} (${_groupCows.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: _rf(16), fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      ),
                      Row(children: [
                        if (_groupCows.length > 1)
                          TextButton.icon(onPressed: _showBatchMove,
                            icon: const Icon(Icons.drive_file_move, size: 16),
                            label: const Text('Batch Move'),
                            style: TextButton.styleFrom(foregroundColor: AppColors.primary)),
                        TextButton(
                          onPressed: () => setState(() { _selectedGroup = null; _groupCows = []; }),
                          child: Text('Close', style: TextStyle(fontSize: _rf(13), color: AppColors.textSecondary))),
                      ]),
                    ]),
                    const SizedBox(height: 8),
                    if (_loadingCows)
                      const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
                    else if (_groupCows.isEmpty)
                      Container(padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                        child: Center(child: Text('No animals in this group', style: TextStyle(color: AppColors.textSecondary))))
                    else
                      ..._groupCows.map(_buildCowTile),
                  ],
                ]),
              ),
            ),
        ),
      ])),
    );
  }

  Widget _buildCowTile(CowData cow) => GestureDetector(
    onTap: () => cow.isCalf ? context.push('/calf/${cow.id}') : context.push('/cow/${cow.id}'),
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4))),
      child: Row(children: [
        Container(width: 40, height: 40,
          decoration: BoxDecoration(color: cow.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
          child: Center(child: Text(
            cow.tagNumber.length > 3 ? cow.tagNumber.substring(cow.tagNumber.length - 3) : cow.tagNumber,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cow.statusColor)))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(cow.tagNumber, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: _rf(14), fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
          Text('${cow.breed} • ${cow.parityLabel}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: _rf(12), color: AppColors.textSecondary)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: cow.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Text(cow.status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cow.statusColor))),
        const SizedBox(width: 4),
        Icon(Icons.chevron_right, size: 18, color: AppColors.textSecondary),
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