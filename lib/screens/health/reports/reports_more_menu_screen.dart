import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'milk_report_detail_screen.dart';
import 'inventory_report_detail_screen.dart';
import 'vaccination_report_screen.dart';
import 'health_issues_report_screen.dart';
import 'treatment_report_screen.dart';
import 'staff_report_screen.dart';
import 'animal_report_screen.dart';
import 'finance_report_screen.dart';
import 'reproduction_report_screen.dart';
import 'feed_report_screen.dart';
import 'package:calviq/screens/reports/exports_screen.dart';
import 'package:calviq/utils/app_theme.dart';

class ReportsMoreScreen extends StatelessWidget {
  const ReportsMoreScreen({super.key});

  static const _reports = [
    _ReportItem(
      title: 'Milk Production',
      subtitle: 'Daily, weekly & monthly yield trends',
      icon: Icons.water_drop_rounded,
      gradient: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
    ),
    _ReportItem(
      title: 'Inventory',
      subtitle: 'Stock in / out movement summary',
      icon: Icons.inventory_2_rounded,
      gradient: [Color(0xFFF59E0B), Color(0xFFD97706)],
    ),
    _ReportItem(
      title: 'Vaccination',
      subtitle: 'Coverage rates & schedules',
      icon: Icons.vaccines_rounded,
      gradient: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
    ),
    _ReportItem(
      title: 'Health Issues',
      subtitle: 'Disease, injury & treatment tracking',
      icon: Icons.health_and_safety_rounded,
      gradient: [Color(0xFFEF4444), Color(0xFFB91C1C)],
    ),
    _ReportItem(
      title: 'Treatment',
      subtitle: 'Medical history & follow-ups',
      icon: Icons.medication_rounded,
      gradient: [Color(0xFF10B981), Color(0xFF047857)],
    ),
    _ReportItem(
      title: 'Staff',
      subtitle: 'Team performance & activity',
      icon: Icons.people_rounded,
      gradient: [Color(0xFF64748B), Color(0xFF334155)],
    ),
    _ReportItem(
      title: 'Animal Report',
      subtitle: 'Herd status, blocks & calf insights',
      icon: Icons.pets_rounded,
      gradient: [Color(0xFF0D9488), Color(0xFF0F766E)],
    ),
    _ReportItem(
      title: 'Finance',
      subtitle: 'Income, expenses & profit/loss',
      icon: Icons.account_balance_wallet_rounded,
      gradient: [Color(0xFF059669), Color(0xFF047857)],
    ),
    _ReportItem(
      title: 'Reproduction',
      subtitle: 'AI services, calvings & conception rate',
      icon: Icons.favorite_rounded,
      gradient: [Color(0xFFEC4899), Color(0xFFBE185D)],
    ),
    _ReportItem(
      title: 'Feed',
      subtitle: 'Daily feed consumption & type breakdown',
      icon: Icons.grass_rounded,
      gradient: [Color(0xFF65A30D), Color(0xFF4D7C0F)],
    ),
    _ReportItem(
      title: 'Exports',
      subtitle: 'Excel & CSV downloads',
      icon: Icons.download_for_offline_outlined,
      gradient: [Color(0xFF0EA5E9), Color(0xFF0369A1)],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      body: CustomScrollView(
        slivers: [
          // ── Premium Header ──────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: const Color(0xFF1E293B),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 20),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 48, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha:0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.analytics_rounded,
                                  color: Colors.white, size: 22),
                            ),
                            const SizedBox(width: 12),
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Analytics & Reports',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800)),
                                Text('Insights across your farm',
                                    style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 13)),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Report Cards ────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final r = _reports[index];
                  return _ReportTile(
                    item: r,
                    onTap: () => _navigate(context, index),
                  );
                },
                childCount: _reports.length,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigate(BuildContext context, int index) {
    final pages = [
      const MilkReportDetailScreen(),
      const InventoryReportDetailScreen(),
      const VaccinationReportScreen(),
      const HealthIssuesReportScreen(),
      const TreatmentReportScreen(),
      const StaffReportScreen(),
      const AnimalReportScreen(),
      const FinanceReportScreen(),
      const ReproductionReportScreen(),
      const FeedReportScreen(),
      const ExportsScreen(),
    ];
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => pages[index]));
  }
}

class _ReportItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  const _ReportItem(
      {required this.title,
      required this.subtitle,
      required this.icon,
      required this.gradient});
}

class _ReportTile extends StatefulWidget {
  final _ReportItem item;
  final VoidCallback onTap;
  const _ReportTile({required this.item, required this.onTap});
  @override
  State<_ReportTile> createState() => _ReportTileState();
}

class _ReportTileState extends State<_ReportTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 100));
    _scale = Tween<double>(begin: 1.0, end: 0.97).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onTapDown: (_) => _ctrl.forward(),
        onTapUp: (_) {
          _ctrl.reverse();
          widget.onTap();
        },
        onTapCancel: () => _ctrl.reverse(),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: item.gradient.first.withValues(alpha:0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4))
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Gradient Icon
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: item.gradient),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                          color: item.gradient.first.withValues(alpha:0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4))
                    ],
                  ),
                  child: Icon(item.icon, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 16),
                // Text
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimary)),
                      const SizedBox(height: 4),
                      Text(item.subtitle,
                          style: TextStyle(
                              fontSize: 13, color: context.textSecondary)),
                    ],
                  ),
                ),
                // Arrow
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                      color: context.iconBoxColor,
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: context.iconColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
