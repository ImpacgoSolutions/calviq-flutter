import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth/auth_service.dart';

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
      _userRole = role == 'admin' ? 'Admin Access' : 'Staff Access';
    });
  }

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      _MenuItem(
        icon: Icons.layers,
        label: 'Block Management',
        color: const Color(0xFF2563EB),
        bgColor: const Color(0xFFDBEAFE),
        route: '/more/block-management',
      ),
      _MenuItem(
        icon: Icons.inventory,
        label: 'Inventory & Stock',
        color: const Color(0xFFD97706),
        bgColor: const Color(0xFFFEF3C7),
        route: '/inventory',
      ),
      _MenuItem(
        icon: Icons.assignment,
        label: 'Reports',
        color: const Color(0xFF16A34A),
        bgColor: const Color(0xFFDCFCE7),
        route: '/health/reports',
      ),
      _MenuItem(
        icon: Icons.pregnant_woman,
        label: 'Reproduction',
        color: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFEDE9FE),
        route: '/herd/reproduction',
      ),
      _MenuItem(
        icon: Icons.grass,
        label: 'Feed & Nutrition',
        color: const Color(0xFF166534),
        bgColor: const Color(0xFFDCFCE7),
        route: '/feed',
      ),
      _MenuItem(
        icon: Icons.account_balance_wallet,
        label: 'Finance & Analytics',
        color: const Color(0xFFB45309),
        bgColor: const Color(0xFFFEF3C7),
        route: '/finance',
      ),
      _MenuItem(
        icon: Icons.verified_user_outlined,
        label: 'Compliance & Reporting',
        color: const Color(0xFFDC2626),
        bgColor: const Color(0xFFFEE2E2),
        route: '/compliance',
      ),
      _MenuItem(
        icon: Icons.task_alt,
        label: 'Task Manager',
        color: const Color(0xFFEA580C),
        bgColor: const Color(0xFFFFF7ED),
        route: '/tasks',
      ),
      _MenuItem(
        icon: Icons.male,
        label: 'Bull & Breeding',
        color: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFEDE9FE),
        route: '/herd/bulls',
      ),
      _MenuItem(
        icon: Icons.vaccines,
        label: 'Insemination Log',
        color: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFEDE9FE),
        route: '/breeding/insemination',
      ),
      _MenuItem(
        icon: Icons.favorite,
        label: 'Heat Detection',
        color: const Color(0xFFDB2777),
        bgColor: const Color(0xFFFCE7F3),
        route: '/breeding/heat-detection',
      ),
      _MenuItem(
        icon: Icons.child_friendly,
        label: 'Calving Records',
        color: const Color(0xFF059669),
        bgColor: const Color(0xFFD1FAE5),
        route: '/herd/calvings',
      ),
      _MenuItem(
        icon: Icons.grass,
        label: 'Dry Cow Management',
        color: const Color(0xFF059669),
        bgColor: const Color(0xFFD1FAE5),
        route: '/herd/dry-cows',
      ),
      _MenuItem(
        icon: Icons.monitor_weight_outlined,
        label: 'Body Condition Score',
        color: const Color(0xFF4F46E5),
        bgColor: const Color(0xFFE0E7FF),
        route: '/herd/bcs',
      ),
      _MenuItem(
        icon: Icons.medical_services_outlined,
        label: 'Mastitis Records',
        color: const Color(0xFFDC2626),
        bgColor: const Color(0xFFFEE2E2),
        route: '/health/mastitis',
      ),
      _MenuItem(
        icon: Icons.people_alt_outlined,
        label: 'Staff Attendance',
        color: const Color(0xFF0891B2),
        bgColor: const Color(0xFFCFFAFE),
        route: '/staff/attendance',
      ),
      _MenuItem(
        icon: Icons.payments_outlined,
        label: 'Staff Payroll',
        color: const Color(0xFF0891B2),
        bgColor: const Color(0xFFCFFAFE),
        route: '/staff/payroll',
      ),
      _MenuItem(
        icon: Icons.pregnant_woman_outlined,
        label: 'Pregnancy Scan',
        color: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFEDE9FE),
        route: '/breeding/pregnancy-scan',
      ),
      _MenuItem(
        icon: Icons.calendar_month_outlined,
        label: 'Calving Calendar',
        color: const Color(0xFF059669),
        bgColor: const Color(0xFFD1FAE5),
        route: '/herd/calving-calendar',
      ),
      _MenuItem(
        icon: Icons.water_drop_outlined,
        label: 'Individual Cow SCC',
        color: const Color(0xFF7C3AED),
        bgColor: const Color(0xFFEDE9FE),
        route: '/milk/cow-scc',
      ),
      _MenuItem(
        icon: Icons.build_outlined,
        label: 'Equipment Maintenance',
        color: const Color(0xFFF97316),
        bgColor: const Color(0xFFFFF7ED),
        route: '/maintenance/equipment',
      ),
      _MenuItem(
        icon: Icons.water_outlined,
        label: 'Water Management',
        color: const Color(0xFF0EA5E9),
        bgColor: const Color(0xFFE0F2FE),
        route: '/farm/water',
      ),
      _MenuItem(
        icon: Icons.picture_as_pdf_outlined,
        label: 'PDF Reports',
        color: const Color(0xFFDC2626),
        bgColor: const Color(0xFFFEE2E2),
        route: '/reports/pdf',
      ),
      if (_isAdmin)
        _MenuItem(
          icon: Icons.people,
          label: 'User Management',
          color: const Color(0xFF0891B2),
          bgColor: const Color(0xFFCFFAFE),
          route: '/more/staff-management',
        ),
      _MenuItem(
        icon: Icons.settings,
        label: 'Settings',
        color: const Color(0xFF57534E),
        bgColor: const Color(0xFFF5F5F4),
        route: '/more/settings',
      ),
    ];

    final quickLinks = [
      _QuickLink(
        icon: Icons.qr_code,
        label: 'QR Scanner',
        color: const Color(0xFF0891B2),
        bgColor: const Color(0xFFCFFAFE),
        route: '/more/qr-scanner',
      ),
      _QuickLink(
        icon: Icons.help_outline,
        label: 'Help Center',
        color: const Color(0xFF4F46E5),
        bgColor: const Color(0xFFE0E7FF),
        route: '/more/help-center',
      ),
      _QuickLink(
        icon: Icons.info_outline,
        label: 'About',
        color: const Color(0xFF059669),
        bgColor: const Color(0xFFD1FAE5),
        route: '/more/about',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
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
                              'Farm Manager',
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
                              color: const Color(0xFF64748B),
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
                              color: const Color(0xFF64748B),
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
                              color: const Color(0xFF64748B),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _buildMenuItem(
                            context,
                            _MenuItem(
                              icon: Icons.update,
                              label: 'App Version 1.0.0',
                              color: const Color(0xFF57534E),
                              bgColor: const Color(0xFFF5F5F4),
                              route: '/more/about',
                            ),
                          ),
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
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
                    color: const Color(0xFF1E293B),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7E5E4), width: 1),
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
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF64748B)),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFEE2E2), width: 1),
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
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.logout, size: 20, color: Color(0xFFDC2626)),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Text(
                    'Log Out',
                    style: TextStyle(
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
        title: const Text(
          'Log Out',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
        ),
        content: const Text(
          'Are you sure you want to log out?',
          style: TextStyle(fontSize: 14, color: Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF64748B)),
            child: const Text('Cancel'),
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
            child: const Text('Log Out'),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: Colors.white,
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
            const SnackBar(content: Text('Logout failed. Please try again.'), backgroundColor: Color(0xFFDC2626)),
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
