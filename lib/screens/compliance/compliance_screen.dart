import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/compliance_service.dart';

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
    final results = await Future.wait([
      ComplianceService.getWithdrawals(),
      ComplianceService.getMovements(days: 30),
    ]);
    if (!mounted) return;
    setState(() {
      _withdrawalCount = results[0].length;
      _movementCount = results[1].length;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Compliance & Reporting',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF1E293B))),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFFDC2626)),
            onPressed: () { setState(() => _loading = true); _load(); },
          ),
        ],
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
                      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Farm Compliance',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                        SizedBox(height: 2),
                        Text('Track withdrawals, movements & generate audit reports',
                            style: TextStyle(fontSize: 12, color: Color(0xFFFCA5A5), height: 1.4)),
                      ])),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  const Text('COMPLIANCE TOOLS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B), letterSpacing: 0.5)),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.no_drinks_outlined,
                    title: 'Withdrawal Period',
                    subtitle: 'Monitor cows under milk withdrawal from medications',
                    color: const Color(0xFFDC2626),
                    bgColor: const Color(0xFFFEE2E2),
                    badgeCount: _withdrawalCount,
                    badgeLabel: 'active',
                    route: '/compliance/withdrawals',
                  ),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.swap_horiz_rounded,
                    title: 'Movement Register',
                    subtitle: 'Record all animal purchases, sales & transfers',
                    color: const Color(0xFF2563EB),
                    bgColor: const Color(0xFFDBEAFE),
                    badgeCount: _movementCount,
                    badgeLabel: '30d',
                    route: '/compliance/movements',
                  ),
                  const SizedBox(height: 12),
                  _hubCard(
                    icon: Icons.file_download_outlined,
                    title: 'Audit & Export',
                    subtitle: 'Generate farm activity reports for inspections',
                    color: const Color(0xFF16A34A),
                    bgColor: const Color(0xFFDCFCE7),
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
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push(route),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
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
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)))),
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
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4)),
            ])),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios, size: 16, color: Color(0xFF94A3B8)),
          ]),
        ),
      ),
    );
  }
}
