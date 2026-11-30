import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/feed_nutrition_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class FeedNutritionScreen extends StatefulWidget {
  const FeedNutritionScreen({super.key});

  @override
  State<FeedNutritionScreen> createState() => _FeedNutritionScreenState();
}

class _FeedNutritionScreenState extends State<FeedNutritionScreen> {
  Map<String, dynamic> _kpis = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadKpis();
  }

  Future<void> _loadKpis() async {
    final cost = await FeedNutritionService.getFeedCostPerLitre(days: 7);
    final rations = await FeedNutritionService.getRations();
    if (!mounted) return;
    final k = (cost['kpis'] as Map?) ?? {};
    setState(() {
      _kpis = {
        'cost_per_litre': k['today_cost_per_litre'] ?? 0,
        'feed_cost_today': k['today_feed_cost'] ?? 0,
        'ration_count': rations.length,
      };
      _loading = false;
    });
  }

  double _rfs(double base) => MediaQuery.of(context).size.width > 800 ? base * 1.1 : base;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 800;
    final hp = isDesktop ? 32.0 : 16.0;

    final features = [
      _Feature(
        icon: Icons.science,
        title: 'feed_ration'.tr(),
        subtitle: 'Design daily meal plans for each group of cows with full nutritional breakdown',
        color: const Color(0xFF166534),
        bgColor: context.successBorderColor,
        route: '/feed/ration',
        tag: 'Design',
      ),
      _Feature(
        icon: Icons.grass,
        title: 'feed_pasture'.tr(),
        subtitle: 'Track grass cover in each paddock and plan rotation schedule',
        color: const Color(0xFF15803D),
        bgColor: context.successBgColor,
        route: '/feed/pasture',
        tag: 'Track',
      ),
      _Feature(
        icon: Icons.inventory_2,
        title: 'feed_inventory'.tr(),
        subtitle: 'Check current stock levels, low-stock alerts and reorder points',
        color: const Color(0xFFD97706),
        bgColor: context.warningBgColor,
        route: '/feed/inventory',
        tag: 'Stock',
      ),
      _Feature(
        icon: Icons.trending_down,
        title: 'feed_cost'.tr(),
        subtitle: 'See how much feed costs you per litre of milk produced each day',
        color: const Color(0xFF0891B2),
        bgColor: const Color(0xFFCFFAFE),
        route: '/feed/cost',
        tag: 'Analyse',
      ),
      _Feature(
        icon: Icons.list_alt,
        title: 'feed_forages'.tr(),
        subtitle: 'Record minerals, vitamins and special feeds given to your cows',
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/feed/forages',
        tag: 'Log',
      ),
      _Feature(
        icon: Icons.share,
        title: 'feed_nutritionist'.tr(),
        subtitle: 'Generate a farm report to share with your nutritionist or advisor',
        color: const Color(0xFFDC2626),
        bgColor: context.errorBgColor,
        route: '/feed/nutritionist',
        tag: 'Share',
      ),
    ];

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                // Header
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF14532D), Color(0xFF166534)],
                    ),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 6, offset: const Offset(0, 3)),
                    ],
                  ),
                  padding: EdgeInsets.fromLTRB(hp, 16, hp, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => context.pop(),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 40, height: 40,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.grass, color: Colors.white, size: 22),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('feed_title'.tr(),
                                    style: TextStyle(fontSize: _rfs(19), fontWeight: FontWeight.w700, color: Colors.white)),
                                Text('Track, plan and optimise your herd\'s diet',
                                    style: TextStyle(fontSize: _rfs(12), color: const Color(0xFFBBF7D0))),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // KPI strip
                      _loading
                          ? const Center(child: SizedBox(height: 36, width: 36, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
                          : _buildKpiStrip(),
                    ],
                  ),
                ),

                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadKpis,
                    color: const Color(0xFF166634),
                    child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.all(hp),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Info banner
                        _infoBanner(),
                        const SizedBox(height: 20),
                        Text('MANAGEMENT FEATURES',
                            style: TextStyle(fontSize: _rfs(11), fontWeight: FontWeight.w600,
                                color: context.textSecondary, letterSpacing: 0.5)),
                        const SizedBox(height: 12),
                        isDesktop ? _buildDesktopGrid(features) : _buildMobileList(features),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.infoBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.infoBorderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, color: Color(0xFF3B82F6), size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How to get started',
                    style: TextStyle(fontSize: _rfs(13), fontWeight: FontWeight.w700, color: const Color(0xFF1E40AF))),
                const SizedBox(height: 4),
                Text(
                  '1. Build your ration recipe in TMR Ration Builder\n'
                  '2. Log what supplements you give in Supplement Log\n'
                  '3. Check Feed Cost per Litre weekly to monitor profit\n'
                  '4. Share the Nutritionist Report with your advisor monthly',
                  style: TextStyle(fontSize: _rfs(12), color: const Color(0xFF1E40AF), height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiStrip() {
    final costPerL = _parseNum(_kpis['cost_per_litre']);
    final feedToday = _parseNum(_kpis['feed_cost_today']);
    final rationCount = (_kpis['ration_count'] as int?) ?? 0;
    return Row(
      children: [
        Expanded(child: _kpiChip('feed_cost'.tr(),
            costPerL == null || costPerL == 0 ? '—' : '₹${costPerL.toStringAsFixed(2)}',
            Icons.water_drop, const Color(0xFF0891B2), 'today')),
        const SizedBox(width: 8),
        Expanded(child: _kpiChip('Feed Cost Today',
            feedToday == null || feedToday == 0 ? '—' : '₹${feedToday.toInt()}',
            Icons.monetization_on, const Color(0xFFD97706), 'total')),
        const SizedBox(width: 8),
        Expanded(child: _kpiChip('Ration Recipes',
            '$rationCount active',
            Icons.science, const Color(0xFF166634), 'recipes')),
      ],
    );
  }

  Widget _kpiChip(String label, String value, IconData icon, Color color, String sub) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: Colors.white)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: _rfs(9), color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildMobileList(List<_Feature> features) {
    return Column(
      children: features.map((f) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _featureCard(f),
      )).toList(),
    );
  }

  Widget _buildDesktopGrid(List<_Feature> features) {
    final rows = <Widget>[];
    for (int i = 0; i < features.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: _featureCard(features[i])),
          const SizedBox(width: 10),
          Expanded(child: i + 1 < features.length ? _featureCard(features[i + 1]) : const SizedBox()),
        ]),
      ));
    }
    return Column(children: rows);
  }

  Widget _featureCard(_Feature f) {
    return InkWell(
      onTap: () => context.push(f.route),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.borderColor),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: f.bgColor, borderRadius: BorderRadius.circular(12)),
              child: Icon(f.icon, color: f.color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: Text(f.title,
                        style: TextStyle(fontSize: _rfs(14), fontWeight: FontWeight.w700, color: context.textPrimary))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: f.bgColor, borderRadius: BorderRadius.circular(20)),
                      child: Text(f.tag, style: TextStyle(fontSize: _rfs(10), color: f.color, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                  const SizedBox(height: 3),
                  Text(f.subtitle,
                      style: TextStyle(fontSize: _rfs(11), color: context.textSecondary, height: 1.4)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: Color(0xFFCBD5E1), size: 18),
          ],
        ),
      ),
    );
  }

  double? _parseNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}

class _Feature {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color bgColor;
  final String route;
  final String tag;
  const _Feature({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.bgColor,
    required this.route,
    required this.tag,
  });
}
