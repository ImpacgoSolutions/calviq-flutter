import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/milk_service.dart';
import '../../widgets/empty_state.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class MilkQualityScreen extends StatefulWidget {
  const MilkQualityScreen({super.key});
  @override
  State<MilkQualityScreen> createState() => _MilkQualityScreenState();
}

class _MilkQualityScreenState extends State<MilkQualityScreen>
    with SingleTickerProviderStateMixin {
  static const _pageSize = 100;
  bool _loading = true;
  bool _loadingMore = false;
  int _total = 0;
  int _generation = 0; // ignores responses of an older load after a refresh
  List<Map<String, dynamic>> _alerts = [];
  Map<String, dynamic> _thresholds = {};
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final gen = ++_generation;
    setState(() => _loading = true);
    final results = await Future.wait([
      MilkService.getQualityAlerts(limit: _pageSize),
      MilkService.getThresholds(),
    ]);
    if (!mounted || gen != _generation) return;
    final alertData = results[0];
    final thresh    = results[1];
    final alerts = List<Map<String, dynamic>>.from(alertData['alerts'] ?? []);
    final total = alertData['total'];
    setState(() {
      _alerts     = alerts;
      _total      = total is num ? total.toInt() : alerts.length;
      _thresholds = alertData['thresholds'] ?? thresh;
      _loading = false;
    });
  }

  /// Next page (newest first, same order as before), appended when the list end is reached.
  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _alerts.length >= _total) return;
    final gen = _generation;
    setState(() => _loadingMore = true);
    final data = await MilkService.getQualityAlerts(limit: _pageSize, offset: _alerts.length);
    if (!mounted || gen != _generation) return;
    final more = List<Map<String, dynamic>>.from(data['alerts'] ?? []);
    final total = data['total'];
    setState(() {
      _alerts = [..._alerts, ...more];
      if (total is num) _total = total.toInt();
      if (more.isEmpty) _total = _alerts.length; // nothing more on the server
      _loadingMore = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(child: Column(children: [
        _appBar(),
        const Divider(height: 1),
        TabBar(
          controller: _tab,
          labelColor: const Color(0xFFDC2626),
          unselectedLabelColor: context.textSecondary,
          indicatorColor: const Color(0xFFDC2626),
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: [
            Tab(text: _loading ? 'milk_quality_alerts_label'.tr() : '${'milk_quality_alerts_label'.tr()} ($_total)'),
            const Tab(text: 'Thresholds'),
          ],
        ),
        Expanded(child: TabBarView(
          controller: _tab,
          children: [
            _alertsTab(),
            _thresholdsTab(),
          ],
        )),
      ])),
    );
  }

  Widget _appBar() => Container(
    color: context.cardColor,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(children: [
      SizedBox(width: 44, height: 44, child: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back, size: 20), padding: EdgeInsets.zero,
      )),
      Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('milk_quality_alerts_label'.tr(), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text('Last 7 days', style: TextStyle(fontSize: 11, color: context.textSecondary)),
      ]))),
      const SizedBox(width: 44, height: 44),
    ]),
  );

  Widget _alertsTab() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)));
    if (_alerts.isEmpty) return const EmptyStateWidget(
      icon: Icons.science_outlined,
      title: 'No Milk Quality Data',
      subtitle: 'Somatic cell count and milk quality test results will appear here.',
    );
    return RefreshIndicator(
      onRefresh: _load,
      color: const Color(0xFFDC2626),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _alerts.length + (_alerts.length < _total ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          if (i >= _alerts.length) {
            // last slot: fetch the next page when it is built (scrolled into view)
            WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator(color: Color(0xFFDC2626))),
            );
          }
          return _alertCard(_alerts[i]);
        },
      ),
    );
  }

  Widget _alertCard(Map<String, dynamic> alert) {
    final tag    = alert['tag_number']?.toString() ?? 'Unknown';
    final date   = alert['entry_date']?.toString() ?? '';
    final label  = date.length >= 10
        ? DateFormat('d MMM').format(DateTime.parse(date.substring(0,10)))
        : date;
    final issues = List<Map<String, dynamic>>.from(alert['issues'] ?? []);
    final hasCritical = issues.any((i) => i['severity'] == 'critical');

    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hasCritical ? const Color(0xFFDC2626) : const Color(0xFFFCA5A5)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 4)],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: hasCritical ? context.errorBgColor : context.warningBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                hasCritical ? Icons.warning_amber : Icons.info_outline,
                size: 18,
                color: hasCritical ? const Color(0xFFDC2626) : const Color(0xFFF59E0B),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tag, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.textPrimary)),
              Text(label, style: TextStyle(fontSize: 11, color: context.textSecondary)),
            ])),
            if (hasCritical)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFDC2626), borderRadius: BorderRadius.circular(6)),
                child: const Text('CRITICAL', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 6, children: issues.map((issue) {
            final isC = issue['severity'] == 'critical';
            final c = isC ? const Color(0xFFDC2626) : const Color(0xFFF59E0B);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: Text('${issue['field']}: ${issue['value']} (limit: ${issue['threshold']})',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c)),
            );
          }).toList()),
        ]),
      ),
    );
  }

  Widget _thresholdsTab() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)));
    return _ThresholdsEditor(
      initial: _thresholds,
      onSaved: (v) async {
        final ok = await MilkService.saveThresholds(v);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ok ? 'common_success'.tr() : 'common_failed'.tr()),
            backgroundColor: ok ? const Color(0xFF15803D) : const Color(0xFFDC2626),
          ));
          if (ok) _load();
        }
      },
    );
  }
}

// ─── Thresholds Editor ───────────────────────────────────────────────────────
class _ThresholdsEditor extends StatefulWidget {
  final Map<String, dynamic> initial;
  final Future<void> Function(Map<String, dynamic>) onSaved;
  const _ThresholdsEditor({required this.initial, required this.onSaved});
  @override
  State<_ThresholdsEditor> createState() => _ThresholdsEditorState();
}

class _ThresholdsEditorState extends State<_ThresholdsEditor> {
  late final Map<String, TextEditingController> _ctrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _ctrl = {
      'scc_warning':           TextEditingController(text: widget.initial['scc_warning']?.toString() ?? '200000'),
      'scc_critical':          TextEditingController(text: widget.initial['scc_critical']?.toString() ?? '400000'),
      'fat_min':               TextEditingController(text: widget.initial['fat_min']?.toString() ?? '3.0'),
      'fat_max':               TextEditingController(text: widget.initial['fat_max']?.toString() ?? '5.5'),
      'protein_min':           TextEditingController(text: widget.initial['protein_min']?.toString() ?? '2.8'),
      'protein_max':           TextEditingController(text: widget.initial['protein_max']?.toString() ?? '4.5'),
      'milk_price_per_liter':  TextEditingController(text: widget.initial['milk_price_per_liter']?.toString() ?? '35.0'),
      'feed_cost_per_cow_day': TextEditingController(text: widget.initial['feed_cost_per_cow_day']?.toString() ?? '120.0'),
    };
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      _section('SCC Thresholds (cells/mL)', [
        _row('Warning Level', _ctrl['scc_warning']!, TextInputType.number),
        _row('Critical Level', _ctrl['scc_critical']!, TextInputType.number),
      ]),
      const SizedBox(height: 16),
      _section('Fat % Range', [
        _row('Minimum', _ctrl['fat_min']!, const TextInputType.numberWithOptions(decimal: true)),
        _row('Maximum', _ctrl['fat_max']!, const TextInputType.numberWithOptions(decimal: true)),
      ]),
      const SizedBox(height: 16),
      _section('Protein % Range', [
        _row('Minimum', _ctrl['protein_min']!, const TextInputType.numberWithOptions(decimal: true)),
        _row('Maximum', _ctrl['protein_max']!, const TextInputType.numberWithOptions(decimal: true)),
      ]),
      const SizedBox(height: 16),
      _section('Pricing (used for Yield vs Cost)', [
        _row('Milk Price per Litre (₹)', _ctrl['milk_price_per_liter']!, const TextInputType.numberWithOptions(decimal: true)),
        _row('Feed Cost per Cow per Day (₹)', _ctrl['feed_cost_per_cow_day']!, const TextInputType.numberWithOptions(decimal: true)),
      ]),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: _saving ? null : () async {
            setState(() => _saving = true);
            await widget.onSaved({
              'scc_warning':           int.tryParse(_ctrl['scc_warning']!.text) ?? 200000,
              'scc_critical':          int.tryParse(_ctrl['scc_critical']!.text) ?? 400000,
              'fat_min':               double.tryParse(_ctrl['fat_min']!.text) ?? 3.0,
              'fat_max':               double.tryParse(_ctrl['fat_max']!.text) ?? 5.5,
              'protein_min':           double.tryParse(_ctrl['protein_min']!.text) ?? 2.8,
              'protein_max':           double.tryParse(_ctrl['protein_max']!.text) ?? 4.5,
              'milk_price_per_liter':  double.tryParse(_ctrl['milk_price_per_liter']!.text) ?? 35.0,
              'feed_cost_per_cow_day': double.tryParse(_ctrl['feed_cost_per_cow_day']!.text) ?? 120.0,
            });
            if (mounted) setState(() => _saving = false);
          },
          icon: _saving
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.save_alt, size: 18),
          label: Text(_saving ? 'common_loading'.tr() : 'common_save'.tr(),
            style: const TextStyle(fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
    ],
  );

  Widget _section(String title, List<Widget> children) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: context.borderColor),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.textPrimary)),
      const SizedBox(height: 12),
      ...children,
    ]),
  );

  Widget _row(String label, TextEditingController ctrl, TextInputType kb) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: TextStyle(fontSize: 13, color: context.textPrimary))),
        const SizedBox(width: 8),
        Expanded(flex: 1, child: TextField(
          controller: ctrl,
          keyboardType: kb,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
          textAlign: TextAlign.center,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFDC2626)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: context.borderColor),
            ),
            filled: true, fillColor: context.inputFillColor,
          ),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        )),
      ]),
    );
}
