// widgets/root_scaffold.dart
import 'package:flutter/material.dart';
import 'package:calviq/widgets/bottom_nav.dart';
import 'package:calviq/services/subscription_service.dart';
import 'package:calviq/widgets/subscription_expired_popup.dart';

class RootScaffold extends StatefulWidget {
  final Widget child;
  final String location;

  const RootScaffold({
    Key? key,
    required this.child,
    required this.location,
  }) : super(key: key);

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  // Routes that show bottom navigation bar (mobile only)
  static const _routesWithBottomNav = {
    '/', // Home/Dashboard
    '/cows', // Cows
    '/health', // Health
    '/more', // More
    '/entry', // Entry
  };

  bool _showBottomNav = true;
  bool _popupShown = false; // Prevent multiple popups

  @override
  void initState() {
    super.initState();
    _updateBottomNavVisibility();
    _checkSubscriptionExpiry();
  }

  @override
  void didUpdateWidget(covariant RootScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != oldWidget.location) {
      _updateBottomNavVisibility();
      _checkSubscriptionExpiry(); // Check again on route change
    }
  }

  void _updateBottomNavVisibility() {
    setState(() {
      _showBottomNav = _routesWithBottomNav.contains(widget.location);
    });
  }

  Future<void> _checkSubscriptionExpiry() async {
    if (_popupShown) return; // Already showing popup

    final expired = await SubscriptionService.isExpired();
    if (expired && mounted) {
      _popupShown = true;
      _showExpiredPopup();
    }
  }

  void _showExpiredPopup() {
    showDialog(
      context: context,
      barrierDismissible: false, // User must choose an action
      builder: (_) => const SubscriptionExpiredPopup(),
    ).then((_) {
      // Reset flag when popup is closed (after logout or upgrade)
      if (mounted) {
        setState(() {
          _popupShown = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 800;

        if (isDesktop) {
          // Desktop: custom side menu + content
          return Scaffold(
            body: Row(
              children: [
                const SideMenu(),
                Expanded(child: widget.child),
              ],
            ),
          );
        } else {
          // Mobile: bottom navigation bar
          return Scaffold(
            body: widget.child,
            bottomNavigationBar: _showBottomNav ? const BottomNav() : null,
          );
        }
      },
    );
  }
}