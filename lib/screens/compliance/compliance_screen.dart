import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/compliance_service.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:calviq/utils/app_theme.dart';

class ComplianceScreen extends StatefulWidget {
  const ComplianceScreen({super.key});
  @override
  State<ComplianceScreen> createState() => _ComplianceScreenState();
}

class _ComplianceScreenState extends State<ComplianceScreen> {
  int _withdrawalCount = 0;
  int _movementCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // The hub only shows two badge counts → request totals, not the lists.
    final results = await Future.wait([
      ComplianceService.getWithdrawalCount(),
      ComplianceService.getMovementCount(days: 30),
    ]);
    if (!mounted) return;
    setState(() {
      _withdrawalCount = results[0];
      _movementCount = results[1];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('compliance_title'.tr(),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.textPrimary)),
        centerTitle: true,
        actions: const [],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFDC2626)))
          : RefreshIndicator(
              color: const Color(0xFFDC2626),
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Header banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(children: [
                      Container(
                        width: 48, height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.verified_user_outlined, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('compliance_title'.tr(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('compliance_subtitle'.tr(),
                            style: const TextStyle(fontSize: 12, color: Color(0xFFFCA5A5), height: 1.4)),
                      ])),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Text('compliance_tools_section'.tr(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                          color: context.textSecondary, letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.no_drinks_outlined,
                    title: 'compliance_withdrawal'.tr(),
                    subtitle: 'compliance_withdrawal_desc'.tr(),
                    color: const Color(0xFFDC2626),
                    bgColor: context.errorBgColor,
                    badgeCount: _withdrawalCount,
                    badgeLabel: 'active',
                    route: '/compliance/withdrawals',
                  ),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.swap_horiz_rounded,
                    title: 'compliance_movement'.tr(),
                    subtitle: 'compliance_movement_desc'.tr(),
                    color: const Color(0xFF2563EB),
                    bgColor: context.infoBgColor,
                    badgeCount: _movementCount,
                    badgeLabel: '30d',
                    route: '/compliance/movements',
                  ),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.file_download_outlined,
                    title: 'compliance_audit'.tr(),
                    subtitle: 'compliance_audit_desc'.tr(),
                    color: const Color(0xFF16A34A),
                    bgColor: context.successBorderColor,
                    route: '/compliance/audit-export',
                  ),
                ],
              ),
            ),
    );
  }

  Widget _hubCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color bgColor,
    int? badgeCount,
    String? badgeLabel,
    required String route,
  }) {
    return Material(
      color: context.cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push(route),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.borderColor),
          ),
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary))),
                if (badgeCount != null && badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
                    child: Text('$badgeCount ${badgeLabel ?? ''}',
                        style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
              ]),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: TextStyle(fontSize: 13, color: context.textSecondary, height: 1.4)),
            ])),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios, size: 16, color: context.textSecondary),
          ]),
        ),
      ),
    );
  }
}
