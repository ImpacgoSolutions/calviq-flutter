import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../services/feed_nutrition_service.dart';
import 'package:calviq/utils/app_theme.dart';

class NutritionistScreen extends StatefulWidget {
  const NutritionistScreen({super.key});

  @override
  State<NutritionistScreen> createState() => _NutritionistScreenState();
}

class _NutritionistScreenState extends State<NutritionistScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await FeedNutritionService.getNutritionistSummary();
    if (!mounted) return;
    setState(() {
      _data = r;
      _loading = false;
    });
  }

  double _rfs(double b) => MediaQuery.of(context).size.width > 800 ? b * 1.1 : b;
  double _n(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final hp = MediaQuery.of(context).size.width > 800 ? 32.0 : 16.0;
    final farm = (_data['farm_summary'] as Map?) ?? {};
    final rations = (_data['ration_recipes'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final pasture = (_data['pasture_latest'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final supplements = (_data['recent_supplements'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    final hasData = rations.isNotEmpty || pasture.isNotEmpty || supplements.isNotEmpty;

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Nutritionist Collaboration',
            style: TextStyle(fontSize: _rfs(18), fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: [
          if (!_loading && hasData)
            IconButton(
              icon: const Icon(Icons.share, color: Color(0xFF166634)),
              tooltip: 'Copy report to clipboard',
              onPressed: () => _copyReport(farm, rations, pasture, supplements),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF166634)))
          : RefreshIndicator(
              onRefresh: _load,
              color: const Color(0xFF166634),
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(hp),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // What this screen does
                _purposeBanner(),
                const SizedBox(height: 20),

                // How to share steps
                _howToShareCard(),
                const SizedBox(height: 20),

                // Generated report header
                _headerCard(farm),
                const SizedBox(height: 20),

                // Ration Recipes
                _sectionHeader('Ration Recipes', Icons.science, const Color(0xFF166534)),
                const SizedBox(height: 8),
                rations.isEmpty
                    ? _emptySection(
                        'No ration recipes added yet.',
                        'Go to TMR Ration Builder to create a recipe — it will appear here automatically.',
                        Icons.science,
                        const Color(0xFF166534),
                        context.successBorderColor,
                        () => context.push('/feed/ration'),
                        'Open TMR Builder',
                      )
                    : Column(children: rations.map((r) => _rationSummaryCard(r)).toList()),
                const SizedBox(height: 20),

                // Pasture
                _sectionHeader('Latest Pasture Covers', Icons.grass, const Color(0xFF15803D)),
                const SizedBox(height: 8),
                pasture.isEmpty
                    ? _emptySection(
                        'No pasture readings recorded.',
                        'Go to Pasture Management and log your paddock covers to include them in the report.',
                        Icons.grass,
                        const Color(0xFF15803D),
                        context.successBgColor,
                        () => context.push('/feed/pasture'),
                        'Open Pasture Screen',
                      )
                    : Column(children: pasture.take(5).map((p) => _pastureRow(p)).toList()),
                const SizedBox(height: 20),

                // Supplements
                _sectionHeader('Recent Supplements (14 days)', Icons.list_alt, const Color(0xFF7C3AED)),
                const SizedBox(height: 8),
                supplements.isEmpty
                    ? _emptySection(
                        'No supplement logs in the last 14 days.',
                        'Go to Forages & Supplement Log and record any minerals, vitamins or special feeds given.',
                        Icons.list_alt,
                        const Color(0xFF7C3AED),
                        context.purpleBgColor,
                        () => context.push('/feed/forages'),
                        'Open Supplement Log',
                      )
                    : Column(children: supplements.take(8).map((s) => _supplementRow(s)).toList()),
                const SizedBox(height: 24),

                // Share button
                if (hasData) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _copyReport(farm, rations, pasture, supplements),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF166534),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.copy),
                      label: Text('Copy Report to Clipboard',
                          style: TextStyle(fontSize: _rfs(15), fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.successBgColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(children: [
                      const Icon(Icons.check_circle_outline, color: Color(0xFF166534), size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'After copying, open WhatsApp → find your nutritionist → paste the report.',
                          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF166534), height: 1.4),
                        ),
                      ),
                    ]),
                  ),
                ] else
                  _noDataCard(),

                const SizedBox(height: 20),
              ]),
            ),
          ),
    );
  }

  // ── Banners ──────────────────────────────────────────────────────────────────

  Widget _purposeBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.infoBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.infoBorderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.lightbulb_outline, color: Color(0xFF3B82F6), size: 16),
          const SizedBox(width: 8),
          Text('What is this screen for?',
              style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF1E40AF))),
        ]),
        const SizedBox(height: 8),
        Text(
          'This screen generates a one-page nutrition summary of your farm — '
          'your ration recipes, pasture covers, and recent supplements — '
          'so you can share it with your nutritionist or advisor in one tap.\n\n'
          'Your nutritionist can review what your cows are eating and advise on improvements '
          'without needing access to your app.',
          style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF1E40AF), height: 1.5),
        ),
      ]),
    );
  }

  Widget _howToShareCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('How to share this report',
            style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: context.textPrimary)),
        const SizedBox(height: 10),
        _step('1', 'Fill in data', 'Add rations, pasture readings, and supplement logs using the other Feed screens.', const Color(0xFF166534)),
        const SizedBox(height: 8),
        _step('2', 'Copy report', 'Tap the green "Copy Report" button below. The full report copies to your phone\'s clipboard.', const Color(0xFF0891B2)),
        const SizedBox(height: 8),
        _step('3', 'Paste & send', 'Open WhatsApp (or Email) → find your nutritionist → paste the report and send.', const Color(0xFFD97706)),
      ]),
    );
  }

  Widget _step(String num, String title, String desc, Color color) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 24, height: 24,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(num, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
      ),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: _rfs(12), fontWeight: FontWeight.w700, color: context.textPrimary)),
        Text(desc, style: TextStyle(fontSize: _rfs(11), color: context.textSecondary, height: 1.4)),
      ])),
    ]);
  }

  // ── Report header card ───────────────────────────────────────────────────────

  Widget _headerCard(Map farm) {
    final generated = _data['generated_at'];
    String genStr = '';
    if (generated != null) {
      try {
        genStr = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(generated.toString()));
      } catch (_) {}
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF14532D), Color(0xFF166534)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.summarize_outlined, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text('Farm Nutrition Report',
              style: TextStyle(fontSize: _rfs(16), fontWeight: FontWeight.w700, color: Colors.white)),
        ]),
        if (genStr.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('Generated: $genStr',
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 8, children: [
          _farmStat('Lactating Cows', '${farm['lactating_cows'] ?? '—'}'),
          _farmStat('Avg Milk/Cow/Day', '${_n(farm['avg_milk_per_cow_l']).toStringAsFixed(1)}L'),
          _farmStat('Feed Cost/Cow/Day', '₹${_n(farm['feed_cost_per_cow_day']).toInt()}'),
          _farmStat('Milk Price', '₹${_n(farm['milk_price_per_litre']).toInt()}/L'),
        ]),
      ]),
    );
  }

  Widget _farmStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Column(children: [
        Text(value,
            style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: Colors.white)),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: _rfs(10), color: Colors.white70)),
      ]),
    );
  }

  // ── Section helpers ──────────────────────────────────────────────────────────

  Widget _sectionHeader(String title, IconData icon, Color color) {
    return Row(children: [
      Icon(icon, color: color, size: 18),
      const SizedBox(width: 8),
      Text(title,
          style: TextStyle(
              fontSize: _rfs(13), fontWeight: FontWeight.w700, color: context.textPrimary)),
    ]);
  }

  Widget _emptySection(String title, String desc, IconData icon, Color color, Color bg,
      VoidCallback onTap, String btnLabel) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor)),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  fontSize: _rfs(12), fontWeight: FontWeight.w600, color: context.textPrimary)),
          const SizedBox(height: 2),
          Text(desc,
              style: TextStyle(fontSize: _rfs(11), color: context.textSecondary, height: 1.4)),
        ])),
        const SizedBox(width: 8),
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(foregroundColor: color),
          child: Text(btnLabel, style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  Widget _noDataCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.borderColor)),
      child: Column(children: [
        const Icon(Icons.info_outline, size: 36, color: Color(0xFF94A3B8)),
        const SizedBox(height: 12),
        Text('Report is empty — add data first',
            style: TextStyle(
                fontSize: _rfs(14), fontWeight: FontWeight.w600, color: context.textPrimary)),
        const SizedBox(height: 8),
        Text(
          'Your report needs at least one ration recipe, pasture reading, or supplement entry '
          'before it can be shared. Use the links above to add data.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: _rfs(12), color: context.textSecondary, height: 1.5),
        ),
      ]),
    );
  }

  // ── Row cards ────────────────────────────────────────────────────────────────

  Widget _rationSummaryCard(Map<String, dynamic> r) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.borderColor)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(color: context.successBorderColor, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.science, color: Color(0xFF166534), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r['name'] ?? '',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, fontSize: _rfs(13), color: context.textPrimary)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _infoTag('Group: ${r['target_group'] ?? 'All'}', const Color(0xFF166534)),
                _infoTag('DM: ${_n(r['total_dm_pct']).toStringAsFixed(1)}%', const Color(0xFF0891B2)),
                _infoTag('CP: ${_n(r['total_protein_pct']).toStringAsFixed(1)}%', const Color(0xFF7C3AED)),
                _infoTag('₹${_n(r['total_cost_per_cow']).toInt()}/cow/day', const Color(0xFFD97706)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _pastureRow(Map<String, dynamic> p) {
    final pre = _n(p['pre_grazing_kg_dm']);
    final preColor = pre >= 2500 && pre <= 3000
        ? const Color(0xFF166534)
        : pre > 0 && pre < 2500 ? const Color(0xFFDC2626) : const Color(0xFFD97706);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10), side: BorderSide(color: context.borderColor)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          const Icon(Icons.grass, color: Color(0xFF166534), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(p['paddock_name'] ?? '',
                style: TextStyle(
                    fontWeight: FontWeight.w600, fontSize: _rfs(13), color: context.textPrimary)),
          ),
          _infoTag('Pre: ${pre.toStringAsFixed(0)}', preColor),
          const SizedBox(width: 4),
          _infoTag('Post: ${_n(p['post_grazing_kg_dm']).toStringAsFixed(0)}', context.textSecondary),
        ]),
      ),
    );
  }

  Widget _supplementRow(Map<String, dynamic> s) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10), side: BorderSide(color: context.borderColor)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          const Icon(Icons.medication, color: Color(0xFF7C3AED), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s['supplement_name'] ?? '',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: _rfs(13))),
              Text(
                '${s['supplement_type'] ?? ''} • '
                '${_n(s['quantity']).toStringAsFixed(1)} ${s['unit'] ?? 'kg'}'
                '${s['block_name'] != null ? ' • ${s['block_name']}' : ''}',
                style: TextStyle(fontSize: 11, color: context.textSecondary),
              ),
            ]),
          ),
          Text(_fmtDate(s['log_date']),
              style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        ]),
      ),
    );
  }

  Widget _infoTag(String t, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(t, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)));

  // ── Copy report ──────────────────────────────────────────────────────────────

  void _copyReport(Map farm, List rations, List pasture, List supplements) {
    final buf = StringBuffer();
    buf.writeln('===== FARM NUTRITION REPORT =====');
    buf.writeln('Generated: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())}');
    buf.writeln();
    buf.writeln('FARM OVERVIEW');
    buf.writeln('Lactating cows: ${farm['lactating_cows'] ?? 0}');
    buf.writeln('Avg milk/cow/day: ${_n(farm['avg_milk_per_cow_l']).toStringAsFixed(1)}L');
    buf.writeln('Feed cost/cow/day: ₹${_n(farm['feed_cost_per_cow_day']).toInt()}');
    buf.writeln('Milk price: ₹${_n(farm['milk_price_per_litre']).toInt()}/L');
    buf.writeln();
    if (rations.isNotEmpty) {
      buf.writeln('RATION RECIPES (${rations.length})');
      for (final r in rations) {
        buf.writeln('• ${r['name']} [${r['target_group'] ?? 'All'}]'
            '  DM:${_n(r['total_dm_pct']).toStringAsFixed(1)}%'
            '  CP:${_n(r['total_protein_pct']).toStringAsFixed(1)}%'
            '  Cost:₹${_n(r['total_cost_per_cow']).toInt()}/cow');
      }
      buf.writeln();
    }
    if (pasture.isNotEmpty) {
      buf.writeln('PASTURE COVERS (${pasture.length} paddocks)');
      for (final p in pasture) {
        buf.writeln('• ${p['paddock_name']}'
            '  Pre:${_n(p['pre_grazing_kg_dm']).toStringAsFixed(0)}'
            '  Post:${_n(p['post_grazing_kg_dm']).toStringAsFixed(0)} kg DM/ha');
      }
      buf.writeln();
    }
    if (supplements.isNotEmpty) {
      buf.writeln('RECENT SUPPLEMENTS (${supplements.length})');
      for (final s in supplements) {
        buf.writeln('• ${_fmtDate(s['log_date'])}'
            '  ${s['supplement_name']}'
            '  ${_n(s['quantity']).toStringAsFixed(1)}${s['unit'] ?? 'kg'}'
            '  [${s['supplement_type']}]');
      }
      buf.writeln();
    }
    buf.writeln('=================================');

    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Report copied! Open WhatsApp and paste it to your nutritionist.'),
      backgroundColor: Color(0xFF166634),
      duration: Duration(seconds: 4),
    ));
  }

  String _fmtDate(dynamic d) {
    if (d == null) return '';
    try {
      return DateFormat('dd MMM').format(DateTime.parse(d.toString()));
    } catch (_) {
      return d.toString();
    }
  }
}
