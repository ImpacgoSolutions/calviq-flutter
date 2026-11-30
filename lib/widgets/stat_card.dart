import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:calviq/utils/app_theme.dart';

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
  int _selectedIndex = 0;

  // Map routes to bottom nav indices
  final List<String> _routes = [
    '/',
    '/cows',
    '/health',
    '/more',
    '/entry',
  ];

  @override
  void initState() {
    super.initState();
    _updateSelectedIndex(widget.location);
  }

  @override
  void didUpdateWidget(covariant RootScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != oldWidget.location) {
      _updateSelectedIndex(widget.location);
    }
  }

  void _updateSelectedIndex(String location) {
    // Extract just the path without query parameters
    final uri = Uri.parse(location);
    final path = uri.path;

    int index = _routes.indexOf(path);
    if (index == -1) {
      index = 0; // Default to home if path not found
    }

    if (_selectedIndex != index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          _selectedIndex = index;
        });
      });
    }
  }

  void _onItemTapped(int index) {
    if (_selectedIndex != index) {
      setState(() {
        _selectedIndex = index;
      });
      context.go(_routes[index]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: _buildBottomNavigationBar(context),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: Colors.transparent,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Curved background with notch for center button
          CustomPaint(
            size: Size(MediaQuery.of(context).size.width, 70),
            painter: _CurvedNavPainter(context.cardColor, context.borderColor),
          ),

          // Navigation items
          Container(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // First two items
                _buildNavItem(context, 0, Icons.home, 'Home'),
                _buildNavItem(context, 1, Icons.pets, 'Cows'),

                // Spacer for center button
                Container(width: 56),

                // Last two items
                _buildNavItem(context, 2, Icons.favorite, 'Health'),
                _buildNavItem(context, 3, Icons.menu, 'More'),
              ],
            ),
          ),

          // Center button
          Positioned(
            top: 4,
            child: _buildCenterButton(4, Icons.add, 'Entry'),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterButton(int index, IconData icon, String label) {
    final isActive = _selectedIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onItemTapped(index),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF166534) : const Color(0xFF94A3B8),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white,
            width: 4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            icon,
            size: 22,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, int index, IconData icon, String label) {
    final isActive = _selectedIndex == index;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _onItemTapped(index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon Container
            Container(
              width: 28,
              height: 28,
              decoration: isActive
                  ? BoxDecoration(
                      color: const Color(0xFF166534).withOpacity(0.08),
                      borderRadius: BorderRadius.circular(14),
                    )
                  : null,
              child: Center(
                child: Icon(
                  icon,
                  size: 20,
                  color: isActive
                      ? const Color(0xFF166534)
                      : const Color(0xFF94A3B8),
                ),
              ),
            ),
            const SizedBox(height: 2),

            // Label
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? const Color(0xFF166534)
                    : context.textSecondary,
                height: 1.1,
              ),
            ),

            // Active indicator
            if (isActive)
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 3,
                height: 3,
                decoration: const BoxDecoration(
                  color: Color(0xFF166534),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Custom painter for curved navigation bar with more subtle curve
class _CurvedNavPainter extends CustomPainter {
  final Color navColor;
  final Color borderColor;
  const _CurvedNavPainter(this.navColor, this.borderColor);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = navColor
      ..style = PaintingStyle.fill;

    final path = Path();

    // Start from bottom-left
    path.moveTo(0, size.height);

    // Line to start of curve on left side
    path.lineTo(0, 12);

    // Left curve (more subtle)
    path.quadraticBezierTo(0, 0, 12, 0);

    // Line to center-left notch start
    path.lineTo(size.width / 2 - 36, 0);

    // Center notch (more subtle for the circular button)
    path.quadraticBezierTo(
      size.width / 2 - 24, 0,
      size.width / 2 - 16, 8,
    );
    path.quadraticBezierTo(
      size.width / 2, 20,
      size.width / 2 + 16, 8,
    );
    path.quadraticBezierTo(
      size.width / 2 + 24, 0,
      size.width / 2 + 36, 0,
    );

    // Line to right curve start
    path.lineTo(size.width - 12, 0);

    // Right curve (more subtle)
    path.quadraticBezierTo(size.width, 0, size.width, 12);

    // Line to bottom-right
    path.lineTo(size.width, size.height);

    // Close the path
    path.close();

    canvas.drawPath(path, paint);

    // Add a subtle top border
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}
