// lib/screens/herd/alerts_screen.dart
//
// DAIRYPRO V2 — Farm Alerts Screen
// Shows all pending livestock management actions:
//   calving_due · dry_off_due · heat_return · open_cow · weaning_due · insurance_expiry
//
// Uses: CowApiService.getAlerts()
// Navigation: tap cow alert → /cow/:id, tap calf alert → /calf/:id

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/cow_api_service.dart';
import '../../utils/constants.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  bool _loading = true;
  Map<String, dynamic> _data = {'total': 0, 'alerts': [], 'summary': {}};
  String _filter = 'all';

  static const _filters = [
    ('all', 'All'),
    ('calving_due', 'Calving'),
    ('dry_off_due', 'Dry-Off'),
    ('heat_return', 'Heat'),
    ('open_cow', 'Open'),
    ('weaning_due', 'Weaning'),
    ('insurance_expiry', 'Insurance'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await CowApiService.getAlerts();
      if (mounted) setState(() { _data = d; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final all = List<Map<String, dynamic>>.from(_data['alerts'] ?? []);
    if (_filter == 'all') return all;
    return all.where((a) => a['type'] == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final total = _data['total'] ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(child: Column(children: [
        _appBar(hp, total),
        const Divider(height: 1, color: Color(0xFFE7E5E4)),
        if (!_loading) _filterBar(hp),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166534)))
          : RefreshIndicator(
              onRefresh: _load,
              child: _filtered.isEmpty
                ? _emptyState()
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: hp, vertical: 12),
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) => _alertCard(_filtered[i]),
                  ),
            )),
      ])),
    );
  }

  Widget _appBar(double hp, int total) => Container(
    color: Colors.white,
    padding: EdgeInsets.symmetric(horizontal: hp, vertical: 8),
    child: Row(children: [
      SizedBox(width: 48, height: 48, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero)),
      Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Farm Alerts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
        if (total > 0) Text('$total pending action${total == 1 ? '' : 's'}',
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
      ]))),
      SizedBox(width: 48, height: 48, child: IconButton(
        onPressed: _load,
        icon: const Icon(Icons.refresh, size: 20), padding: EdgeInsets.zero)),
    ]));

  Widget _filterBar(double hp) => Container(
    height: 44,
    color: Colors.white,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: hp, vertical: 6),
      children: _filters.map((f) {
        final on = _filter == f.$1;
        final summary = Map<String, dynamic>.from(_data['summary'] ?? {});
        final count = summary[f.$1] ?? (f.$1 == 'all' ? (_data['total'] ?? 0) : 0);
        return GestureDetector(
          onTap: () => setState(() => _filter = f.$1),
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: on ? AppColors.primary : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: on ? AppColors.primary : const Color(0xFFE2E8F0))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(f.$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: on ? Colors.white : AppColors.textSecondary)),
              if (count > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: on ? Colors.white.withOpacity(0.3) : const Color(0xFFDC2626),
                    borderRadius: BorderRadius.circular(10)),
                  child: Text('$count', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                    color: on ? Colors.white : Colors.white))),
              ],
            ])));
      }).toList()));

  Widget _alertCard(Map<String, dynamic> alert) {
    final config = _alertConfig(alert['type'] as String? ?? '');
    final severity = alert['severity'] as String? ?? 'medium';
    final sevColor = _severityColor(severity);
    final isCalf = alert['is_calf'] == true;

    return GestureDetector(
      onTap: () {
        final id = alert['cow_id']?.toString() ?? '';
        if (id.isEmpty) return;
        if (isCalf) context.push('/calf/$id');
        else context.push('/cow/$id');
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE7E5E4)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: IntrinsicHeight(child: Row(children: [
          Container(width: 4,
            decoration: BoxDecoration(color: sevColor, borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)))),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 40, height: 40,
                decoration: BoxDecoration(color: config.$2.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(config.$1, color: config.$2, size: 20)),
            ])),
          Expanded(child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(alert['title']?.toString() ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)))),
                _severityBadge(severity, sevColor),
              ]),
              const SizedBox(height: 3),
              Text(alert['message']?.toString() ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 6),
              Row(children: [
                Flexible(
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(6)),
                    child: Text(alert['tag_number']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF475569))))),
                const SizedBox(width: 6),
                if (isCalf)
                  Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFFCE7F3), borderRadius: BorderRadius.circular(6)),
                    child: const Text('Calf', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFFEC4899)))),
              ]),
            ]))),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Icon(Icons.chevron_right, size: 18, color: Color(0xFFCBD5E1))),
        ])),
      ),
    );
  }

  Widget _severityBadge(String severity, Color c) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
    child: Text(severity.toUpperCase(), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: c)));

  Widget _emptyState() => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 80),
      const Icon(Icons.check_circle_outline, size: 64, color: Color(0xFF10B981)),
      const SizedBox(height: 16),
      const Text('No Pending Alerts', textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
      const SizedBox(height: 8),
      Text(_filter == 'all' ? 'All animals are on track.' : 'No ${_filterLabel(_filter)} alerts.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, color: Color(0xFF64748B))),
    ]);

  String _filterLabel(String f) => _filters.firstWhere((x) => x.$1 == f, orElse: () => (f, f)).$2;

  Color _severityColor(String s) => switch (s) {
    'critical' => const Color(0xFFDC2626),
    'high'     => const Color(0xFFEA580C),
    'medium'   => const Color(0xFFF59E0B),
    _          => const Color(0xFF6B7280),
  };

  (IconData, Color) _alertConfig(String type) => switch (type) {
    'calving_due'      => (Icons.child_friendly,         const Color(0xFF7C3AED)),
    'dry_off_due'      => (Icons.wb_sunny,               const Color(0xFFF59E0B)),
    'heat_return'      => (Icons.favorite,               const Color(0xFFEC4899)),
    'open_cow'         => (Icons.radio_button_unchecked, const Color(0xFF6B7280)),
    'weaning_due'      => (Icons.no_food,                const Color(0xFF3B82F6)),
    'insurance_expiry' => (Icons.shield,                 const Color(0xFF059669)),
    _                  => (Icons.notifications,          const Color(0xFF64748B)),
  };
}
