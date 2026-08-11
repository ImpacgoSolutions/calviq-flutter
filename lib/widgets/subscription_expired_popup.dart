import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/auth/auth_service.dart';
import 'package:url_launcher/url_launcher.dart';

class SubscriptionExpiredPopup extends StatefulWidget {
  const SubscriptionExpiredPopup({super.key});

  @override
  State<SubscriptionExpiredPopup> createState() =>
      _SubscriptionExpiredPopupState();
}

class _SubscriptionExpiredPopupState extends State<SubscriptionExpiredPopup> {
  bool _isLoggingOut = false;

  Future<void> _logout() async {
    setState(() => _isLoggingOut = true);
    try {
      await AuthService.logout();
      if (context.mounted) {
        context.go('/login');
      }
    } catch (e) {
      print('Logout error: $e');
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }
  Future<void> _launchEmail() async {
  final Uri emailUri = Uri(
    scheme: 'mailto',
    path: 'impacgodeveloper@gmail.com',
    query: 'subject=DFMS Subscription Upgrade&body=Hello, I want to upgrade my plan.',
  );

  if (await canLaunchUrl(emailUri)) {
    await launchUrl(emailUri);
  }
}

Future<void> _launchCall() async {
  final Uri phoneUri = Uri(
    scheme: 'tel',
    path: '+91986632418',
  );

  if (await canLaunchUrl(phoneUri)) {
    await launchUrl(phoneUri);
  }
}

  void _showPlansDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose a Plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select the plan that best fits your farm:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            _buildPlanTile(
              title: 'Starter',
              subtitle: 'Up to 50 cows | 3 staff users',
              features:
                  'Milk tracking, cow profiles, health records, reports, PDF export',
              onTap: () => _contactAdmin(ctx, 'Starter'),
            ),
            const Divider(),
            _buildPlanTile(
              title: 'Professional',
              subtitle: 'Up to 200 cows | 10 staff users',
              features:
                  'Everything in Starter + inventory, block management, vaccination, staff management, advanced reports',
              onTap: () => _contactAdmin(ctx, 'Professional'),
            ),
            const Divider(),
            _buildPlanTile(
              title: 'Enterprise',
              subtitle: 'Unlimited cows | Unlimited staff',
              features:
                  'Everything in Professional + API access, priority support, custom analytics, multi-location',
              onTap: () => _contactAdmin(ctx, 'Enterprise'),
            ),
            const SizedBox(height: 8),
            Text(
              '* Contact your administrator to complete the upgrade.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanTile({
    required String title,
    required String subtitle,
    required String features,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle),
          trailing: ElevatedButton(
            onPressed: onTap,
            child: const Text('Select'),
          ),
          onTap: onTap,
        ),
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(features,
              style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        ),
      ],
    );
  }

  void _contactAdmin(BuildContext context, String plan) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Contact Administrator'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Please contact your farm administrator to upgrade to the $plan plan.\n\n'
            'They will be able to complete the subscription process for you.',
          ),
          const SizedBox(height: 20),

          // 🔥 NEW ACTION BUTTONS
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _launchEmail,
                  icon: const Icon(Icons.email),
                  label: const Text('Email'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF166534),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _launchCall,
                  icon: const Icon(Icons.call),
                  label: const Text('Call'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false, // Prevent back button
      child: AlertDialog(
        title: const Text('Subscription Expired'),
        content: const Text(
          'Your free trial has ended. Please upgrade to continue using the app.',
        ),
        actions: [
          TextButton(
            onPressed: _isLoggingOut ? null : _logout,
            child: _isLoggingOut
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Logout'),
          ),
          ElevatedButton(
            onPressed: _showPlansDialog,
            child: const Text('Upgrade'),
          ),
        ],
      ),
    );
  }
}
