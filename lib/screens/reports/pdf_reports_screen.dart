import 'package:flutter/material.dart';
import 'package:calviq/utils/app_theme.dart';
import '../../services/pdf_report_service.dart';

class PdfReportsScreen extends StatefulWidget {
  const PdfReportsScreen({super.key});

  @override
  State<PdfReportsScreen> createState() => _PdfReportsScreenState();
}

class _PdfReportsScreenState extends State<PdfReportsScreen> {
  final Set<int> _loadingCards = {};

  static const _green = Color(0xFF16A34A);

  Future<void> _generate(int index, Future<void> Function() task) async {
    setState(() => _loadingCards.add(index));
    try {
      await task();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF ready to share'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error generating PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingCards.remove(index));
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = [
      _ReportConfig(
        index: 0,
        icon: Icons.pets,
        iconColor: const Color(0xFF059669),
        iconBg: const Color(0xFFD1FAE5),
        title: 'Herd Summary Report',
        description:
            'Complete list of all animals, breeds, ages and current status',
        onGenerate: PdfReportService.generateHerdReport,
      ),
      _ReportConfig(
        index: 1,
        icon: Icons.medical_services,
        iconColor: const Color(0xFFDC2626),
        iconBg: context.errorBgColor,
        title: 'Health Records Report',
        description: 'Treatments, vaccinations and vet visit history',
        onGenerate: PdfReportService.generateHealthReport,
      ),
      _ReportConfig(
        index: 2,
        icon: Icons.account_balance_wallet,
        iconColor: const Color(0xFFD97706),
        iconBg: context.warningBgColor,
        title: 'Finance Report',
        description:
            'Income, expenses and net profit summary with all transactions',
        onGenerate: PdfReportService.generateFinanceReport,
      ),
      _ReportConfig(
        index: 3,
        icon: Icons.water_drop,
        iconColor: const Color(0xFF2563EB),
        iconBg: context.infoBgColor,
        title: 'Milk Production Report',
        description:
            'Weekly milk totals with morning and evening session breakdown',
        onGenerate: PdfReportService.generateMilkReport,
      ),
    ];

    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        title: const Text('PDF Reports'),
        backgroundColor: context.surfaceColor,
        foregroundColor: Colors.black87,
        elevation: 0,
        surfaceTintColor: context.surfaceColor,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: reports.length,
        itemBuilder: (context, i) {
          final report = reports[i];
          return _ReportCard(
            config: report,
            isLoading: _loadingCards.contains(report.index),
            accentColor: _green,
            onTap: () => _generate(report.index, report.onGenerate),
          );
        },
      ),
    );
  }
}

class _ReportConfig {
  final int index;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String description;
  final Future<void> Function() onGenerate;

  const _ReportConfig({
    required this.index,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.description,
    required this.onGenerate,
  });
}

class _ReportCard extends StatelessWidget {
  final _ReportConfig config;
  final bool isLoading;
  final Color accentColor;
  final VoidCallback onTap;

  const _ReportCard({
    required this.config,
    required this.isLoading,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border.all(color: context.borderColor),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: config.iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(config.icon, color: config.iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    config.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    config.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 36,
              child: isLoading
                  ? OutlinedButton(
                      onPressed: null,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                            color: accentColor.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(accentColor),
                        ),
                      ),
                    )
                  : OutlinedButton.icon(
                      onPressed: onTap,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accentColor,
                        side: BorderSide(color: accentColor),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: const Icon(Icons.picture_as_pdf, size: 16),
                      label: const Text(
                        'Generate PDF',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
