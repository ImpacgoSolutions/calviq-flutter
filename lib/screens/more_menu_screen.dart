import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth/auth_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class MoreMenuScreen extends StatefulWidget {
  const MoreMenuScreen({super.key});

  @override
  State<MoreMenuScreen> createState() => _MoreMenuScreenState();
}

class _MoreMenuScreenState extends State<MoreMenuScreen> {
  bool _isAdmin = false;
  String _userRole = 'Staff Access';

  double get _horizontalPadding {
    final width = MediaQuery.of(context).size.width;
    return width > 800 ? 32.0 : 16.0;
  }

  double _responsiveFontSize(double baseSize) {
    final width = MediaQuery.of(context).size.width;
    return width > 800 ? baseSize * 1.1 : baseSize;
  }

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final role = await AuthService.getUserRole();
    if (!mounted) return;
    setState(() {
      _isAdmin = role == 'admin';
      _userRole = role == 'admin' ? 'Admin Access'.tr() : 'Staff Access'.tr();
    });
  }

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      _MenuItem(
        icon: Icons.layers,
        label: 'more_block_mgmt'.tr(),
        color: const Color(0xFF2563EB),
        bgColor: context.infoBgColor,
        route: '/more/block-management',
      ),
      _MenuItem(
        icon: Icons.inventory,
        label: 'more_inventory'.tr(),
        color: const Color(0xFFD97706),
        bgColor: context.warningBgColor,
        route: '/inventory',
      ),
      _MenuItem(
        icon: Icons.assignment,
        label: 'reports_pdf'.tr(),
        color: const Color(0xFF16A34A),
        bgColor: context.successBgColor,
        route: '/health/reports',
      ),
      _MenuItem(
        icon: Icons.pregnant_woman,
        label: 'breeding_reproduction'.tr(),
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/herd/reproduction',
      ),
      _MenuItem(
        icon: Icons.grass,
        label: 'more_feed'.tr(),
        color: const Color(0xFF166534),
        bgColor: context.successBgColor,
        route: '/feed',
      ),
      _MenuItem(
        icon: Icons.account_balance_wallet,
        label: 'more_finance'.tr(),
        color: const Color(0xFFB45309),
        bgColor: context.warningBgColor,
        route: '/finance',
      ),
      _MenuItem(
        icon: Icons.verified_user_outlined,
        label: 'more_compliance'.tr(),
        color: const Color(0xFFDC2626),
        bgColor: context.errorBgColor,
        route: '/compliance',
      ),
      _MenuItem(
        icon: Icons.task_alt,
        label: 'more_tasks'.tr(),
        color: const Color(0xFFEA580C),
        bgColor: context.amberBgColor,
        route: '/tasks',
      ),
      _MenuItem(
        icon: Icons.male,
        label: 'more_breeding'.tr(),
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/herd/bulls',
      ),
      _MenuItem(
        icon: Icons.vaccines,
        label: 'breeding_insemination'.tr(),
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/breeding/insemination',
      ),
      _MenuItem(
        icon: Icons.favorite,
        label: 'breeding_heat_detection'.tr(),
        color: const Color(0xFFDB2777),
        bgColor: context.pinkBgColor,
        route: '/breeding/heat-detection',
      ),
      _MenuItem(
        icon: Icons.child_friendly,
        label: 'breeding_calving_records'.tr(),
        color: const Color(0xFF059669),
        bgColor: context.successBgColor,
        route: '/herd/calvings',
      ),
      _MenuItem(
        icon: Icons.grass,
        label: 'breeding_dry_cow'.tr(),
        color: const Color(0xFF059669),
        bgColor: context.successBgColor,
        route: '/herd/dry-cows',
      ),
      _MenuItem(
        icon: Icons.monitor_weight_outlined,
        label: 'breeding_bcs'.tr(),
        color: const Color(0xFF4F46E5),
        bgColor: context.purpleBgColor,
        route: '/herd/bcs',
      ),
      _MenuItem(
        icon: Icons.medical_services_outlined,
        label: 'health_title'.tr(),
        color: const Color(0xFFDC2626),
        bgColor: context.errorBgColor,
        route: '/health/mastitis',
      ), 
      _MenuItem(
        icon: Icons.people_alt_outlined,
        label: 'staff_attendance'.tr(),
        color: const Color(0xFF0891B2),
        bgColor: context.skyBgColor,
        route: '/staff/attendance',
      ),
      _MenuItem(
        icon: Icons.payments_outlined,
        label: 'staff_payroll'.tr(),
        color: const Color(0xFF0891B2),
        bgColor: context.skyBgColor,
        route: '/staff/payroll',
      ),
      _MenuItem(
        icon: Icons.pregnant_woman_outlined,
        label: 'breeding_pregnancy_scan'.tr(),
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/breeding/pregnancy-scan',
      ),
      _MenuItem(
        icon: Icons.calendar_month_outlined,
        label: 'breeding_calving_calendar'.tr(),
        color: const Color(0xFF059669),
        bgColor: context.successBgColor,
        route: '/herd/calving-calendar',
      ),
      _MenuItem(
        icon: Icons.water_drop_outlined,
        label: 'milk_quality_alerts_label'.tr(),
        color: const Color(0xFF7C3AED),
        bgColor: context.purpleBgColor,
        route: '/milk/cow-scc',
      ),
      _MenuItem(
        icon: Icons.build_outlined,
        label: 'maintenance_title'.tr(),
        color: const Color(0xFFF97316),
        bgColor: context.amberBgColor,
        route: '/maintenance/equipment',
      ),
      _MenuItem(
        icon: Icons.water_outlined,
        label: 'water_title'.tr(),
        color: const Color(0xFF0EA5E9),
        bgColor: context.skyBgColor,
        route: '/farm/water',
      ),
      _MenuItem(
        icon: Icons.picture_as_pdf_outlined,
        label: 'reports_pdf'.tr(),
        color: const Color(0xFFDC2626),
        bgColor: context.errorBgColor,
        route: '/reports/pdf',
      ),
      if (_isAdmin)
        _MenuItem(
          icon: Icons.people,
          label: 'staff_management'.tr(),
          color: const Color(0xFF0891B2),
          bgColor: context.skyBgColor,
          route: '/more/staff-management',
        ),
      _MenuItem(
        icon: Icons.settings,
        label: 'more_settings'.tr(),
        color: const Color(0xFF57534E),
        bgColor: context.iconBoxColor,
        route: '/more/settings',
      ),
    ];

    final quickLinks = [
      _QuickLink(
        icon: Icons.qr_code,
        label: 'more_qr_scanner'.tr(),
        color: const Color(0xFF0891B2),
        bgColor: context.skyBgColor,
        route: '/more/qr-scanner',
      ),
      _QuickLink(
        icon: Icons.help_outline,
        label: 'more_help_center'.tr(),
        color: const Color(0xFF4F46E5),
        bgColor: context.purpleBgColor,
        route: '/more/help-center',
      ),
      _QuickLink(
        icon: Icons.info_outline,
        label: 'more_about'.tr(),
        color: const Color(0xFF059669),
        bgColor: context.successBgColor,
        route: '/more/about',
      ),
    ];

    return Scaffold(
      backgroundColor: context.bgColor,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF14532D), Color(0xFF166534)],
                    ),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.fromLTRB(_horizontalPadding, 44, _horizontalPadding, 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: const Center(
                          child: Text(
                            'FM',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'CALVIQ',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _userRole,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFBBF7D0),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: Colors.white.withValues(alpha: 0.12),
                        shape: const CircleBorder(),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => context.push('/user-profile'),
                          child: const Padding(
                            padding: EdgeInsets.all(10),
                            child: Icon(Icons.person_outline, size: 20, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Padding(
                      padding: EdgeInsets.all(_horizontalPadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QUICK LINKS',
                            style: TextStyle(
                              fontSize: _responsiveFontSize(11),
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: quickLinks.asMap().entries.map((entry) {
                              final link = entry.value;
                              final index = entry.key;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: index < quickLinks.length - 1 ? 8 : 0,
                                  ),
                                  child: _buildQuickLink(context, link),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'MANAGEMENT TOOLS',
                            style: TextStyle(
                              fontSize: _responsiveFontSize(11),
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...menuItems.map((item) {
                            return Column(
                              children: [
                                _buildMenuItem(context, item),
                                if (item != menuItems.last) const SizedBox(height: 12),
                              ],
                            );
                          }),
                          const SizedBox(height: 24),
                          Text(
                            'SYSTEM',
                            style: TextStyle(
                              fontSize: _responsiveFontSize(11),
                              fontWeight: FontWeight.w600,
                              color: context.textSecondary,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildMenuItem(
                            context,
                            _MenuItem(
                              icon: Icons.update,
                              label: 'about_version'.tr(),
                              color: const Color(0xFF57534E),
                              bgColor: context.iconBoxColor,
                              route: '/more/about',
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildDeleteAccountButton(context),
                          const SizedBox(height: 12),
                          _buildLogoutButton(context),
                          const SizedBox(height: 32),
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

  Widget _buildQuickLink(BuildContext context, _QuickLink link) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (link.route != null) context.push(link.route!);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            color: context.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: link.bgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(child: Icon(link.icon, size: 20, color: link.color)),
                ),
                const SizedBox(height: 8),
                Text(
                  link.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: _responsiveFontSize(12),
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, _MenuItem item) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (item.route != null) context.push(item.route!);
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: item.bgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(item.icon, size: 20, color: item.color),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: _responsiveFontSize(14),
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios, size: 16, color: context.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteAccountButton(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push('/more/delete-account'),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.delete_forever_outlined,
                      size: 20, color: Color(0xFFDC2626)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'Delete Account',
                    style: TextStyle(
                      fontSize: _responsiveFontSize(14),
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16, color: context.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.errorBgColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showLogoutConfirmationDialog(context),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.errorBgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.logout, size: 20, color: Color(0xFFDC2626)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'nav_log_out'.tr(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFDC2626),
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

  void _showLogoutConfirmationDialog(BuildContext outerContext) {
    showDialog(
      context: outerContext,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'nav_log_out'.tr(),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: outerContext.textPrimary),
        ),
        content: Text(
          'nav_logout_confirm'.tr(),
          style: TextStyle(fontSize: 14, color: outerContext.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF64748B)),
            child: Text('common_cancel'.tr()),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogContext); // close confirmation immediately (sync)
              _doLogout(); // async, uses State.mounted + State.context
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('nav_log_out'.tr()),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: outerContext.cardColor,
      ),
    );
  }

  Future<void> _doLogout() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('isLoggedIn');
      await prefs.remove('userData');
      await prefs.reload();

      final stillLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      if (!stillLoggedIn) {
        await Future.delayed(const Duration(milliseconds: 200));
        if (mounted) context.go('/login'); // State.context — safe after mounted check
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('nav_logout_error'.tr()), backgroundColor: const Color(0xFFDC2626)),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: const Color(0xFFDC2626)),
        );
      }
    }
  }
}

class _MenuItem {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final String? route;

  _MenuItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    this.route,
  });
}

class _QuickLink {
  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final String? route;

  _QuickLink({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    this.route,
  });
}
