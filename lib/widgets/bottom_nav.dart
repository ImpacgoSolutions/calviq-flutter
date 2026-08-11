import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ----------------------------------------------------------------------
// Mobile bottom navigation bar (original)
// ----------------------------------------------------------------------
class BottomNav extends StatelessWidget {
  const BottomNav({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth > 800;

    if (isDesktop) {
      return const SizedBox.shrink(); // side menu is used instead
    } else {
      return const _BottomNavBar();
    }
  }
}

// ----------------------------------------------------------------------
// Desktop Side Menu – custom, beautiful, and functional
// ----------------------------------------------------------------------
class SideMenu extends StatefulWidget {
  const SideMenu({super.key});

  @override
  State<SideMenu> createState() => _SideMenuState();
}

class _SideMenuState extends State<SideMenu> {
  @override
  Widget build(BuildContext context) {
    final currentPath = GoRouterState.of(context).uri.path;

    final menuItems = [
      _MenuItem(Icons.home_outlined, Icons.home, 'Dashboard', '/'),
      _MenuItem(Icons.pets_outlined, Icons.pets, 'Cows', '/cows'),
      _MenuItem(Icons.add, Icons.add, 'Daily Entry', '/entry'),
      _MenuItem(Icons.favorite_outline, Icons.favorite, 'Health', '/health'),
      _MenuItem(Icons.menu_outlined, Icons.menu, 'More', '/more'),
    ];

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Farm Logo / Header
          Container(
  padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
  child: Column(
    children: [
      // 🔥 LOGO
      Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0xFF166534).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/logo.png',
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),

      const SizedBox(height: 14),

      // 🔥 BRAND NAME
      const Text(
        'IMPACGO SOLUTIONS',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: Color(0xFF1E293B),
        ),
      ),

      const SizedBox(height: 4),

      // 🔥 SUBTITLE (PROFESSIONAL)
      const Text(
        'Dairy Farm Management System',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          color: Color(0xFF64748B),
          fontWeight: FontWeight.w400,
        ),
      ),
    ],
  ),
),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 24),

          // Menu Items
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: menuItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = menuItems[index];
                final isActive = _isActive(currentPath, item.path);
                return _buildMenuItem(context, item, isActive);
              },
            ),
          ),

          // Bottom section – Settings & Logout
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                // const SizedBox(height: 16),
                // // Settings
                // _buildMenuItem(
                //   context,
                //   _MenuItem(Icons.settings_outlined, Icons.settings, 'Settings', '/more/settings'),
                //   false,
                // ),
                const SizedBox(height: 8),
                // Logout (destructive)
                _buildLogoutButton(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, _MenuItem item, bool isActive,
      {bool isDestructive = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          GoRouter.of(context).go(item.path);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? const Color(0xFF166534) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                isActive ? item.activeIcon : item.icon,
                size: 22,
                color: isActive
                    ? Colors.white
                    : (isDestructive ? Colors.red.shade400 : const Color(0xFF64748B)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  item.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive
                        ? Colors.white
                        : (isDestructive ? Colors.red.shade400 : const Color(0xFF1E293B)),
                  ),
                ),
              ),
              if (isActive)
                const Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: Colors.white,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _showLogoutConfirmationDialog(context),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.logout_outlined,
                size: 22,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Logout',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutConfirmationDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => AlertDialog(
        title: const Text(
          'Log Out',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        content: const Text(
          'Are you sure you want to log out?',
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF64748B),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF64748B),
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              // Show loading indicator
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => const Center(
                  child: CircularProgressIndicator(),
                ),
              );

              await Future.delayed(const Duration(milliseconds: 100));
              await _performLogout(context);

              if (context.mounted) {
                Navigator.pop(context); // Close loading dialog
                Navigator.pop(context); // Close confirmation dialog
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Log Out'),
          ),
        ],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        backgroundColor: Colors.white,
      ),
    );
  }

  Future<void> _performLogout(BuildContext context) async {
    print('🔄 Starting logout process...');

    try {
      final prefs = await SharedPreferences.getInstance();

      final isLoggedInBefore = prefs.getBool('isLoggedIn') ?? false;
      print('📊 Before logout - isLoggedIn: $isLoggedInBefore');

      await prefs.remove('isLoggedIn');
      await prefs.remove('userData');

      await prefs.reload();
      final isLoggedInAfter = prefs.getBool('isLoggedIn') ?? false;
      print('📊 After logout - isLoggedIn: $isLoggedInAfter');

      if (!isLoggedInAfter) {
        print('✅ User logged out successfully');
        await Future.delayed(const Duration(milliseconds: 300));

        if (context.mounted) {
          print('🚀 Navigating to login screen...');
          context.go('/login');
        }
      } else {
        print('❌ Logout failed - isLoggedIn still true');
        _showLogoutErrorDialog(context, 'Logout failed. Please try again.');
      }
    } catch (e) {
      print('❌ Error during logout: $e');
      _showLogoutErrorDialog(context, 'Error: ${e.toString()}');
    }
  }

  void _showLogoutErrorDialog(BuildContext context, String errorMessage) {
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Logout Error'),
          content: Text(errorMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  bool _isActive(String currentPath, String itemPath) {
    if (itemPath == '/') return currentPath == '/';
    return currentPath == itemPath || currentPath.startsWith('$itemPath/');
  }
}

// Helper class for menu items
class _MenuItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String path;

  const _MenuItem(this.icon, this.activeIcon, this.label, this.path);
}

// ----------------------------------------------------------------------
// Mobile bottom navigation bar (original, unchanged)
// ----------------------------------------------------------------------
class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar();

  @override
  Widget build(BuildContext context) {
    final currentPath = GoRouterState.of(context).uri.path;

    if (_shouldHide(currentPath)) {
      return const SizedBox.shrink();
    }

    final navItems = [
      _NavItem(Icons.home_outlined, Icons.home, 'Home', '/'),
      _NavItem(Icons.pets_outlined, Icons.pets, 'Cows', '/cows'),
      _NavItem(Icons.add, Icons.add, 'Entry', '/entry', true),
      _NavItem(Icons.favorite_outline, Icons.favorite, 'Health', '/health'),
      _NavItem(Icons.menu_outlined, Icons.menu, 'More', '/more'),
    ];

    return SafeArea(
      top: false,
      child: Container(
        height: 68,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(40),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: navItems.map((item) {
            return _AnimatedNavItem(
              item: item,
              isActive: _isActive(currentPath, item.path),
              onTap: () => context.go(item.path),
            );
          }).toList(),
        ),
      ),
    );
  }

  bool _isActive(String currentPath, String itemPath) {
    if (itemPath == '/') return currentPath == '/';
    return currentPath == itemPath || currentPath.startsWith('$itemPath/');
  }

  bool _shouldHide(String currentPath) {
    return currentPath.startsWith('/log-milk') ||
        currentPath.startsWith('/health-entry') ||
        currentPath.startsWith('/inventory') ||
        currentPath.startsWith('/block-management') ||
        currentPath.startsWith('/add-cow') ||
        currentPath.startsWith('/cows/') ||
        currentPath.startsWith('/health/') ||
        currentPath.startsWith('/more/');
  }
}

// ----------------------------------------------------------------------
// Animated nav item (original, unchanged)
// ----------------------------------------------------------------------
class _AnimatedNavItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _AnimatedNavItem({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(
          horizontal: isActive ? 18 : 10,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF14532D) : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? item.activeIcon : item.icon,
              size: 22,
              color: isActive ? Colors.white : const Color(0xFF6B7280),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: SizedBox(width: isActive ? 8 : 0),
            ),
            AnimatedOpacity(
              opacity: isActive ? 1 : 0,
              duration: const Duration(milliseconds: 200),
              child: isActive
                  ? Text(
                      item.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// NavItem model (original)
// ----------------------------------------------------------------------
class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String path;
  final bool isEntry;

  const _NavItem(
    this.icon,
    this.activeIcon,
    this.label,
    this.path, [
    this.isEntry = false,
  ]);
}