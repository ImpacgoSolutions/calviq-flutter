// lib/screens/health/health_reports_screen.dart

import 'package:flutter/material.dart';
import 'package:calviq/utils/app_theme.dart';

import 'reports/inventory_report_detail_screen.dart';
import 'reports/milk_report_detail_screen.dart';
import 'reports/cow_block_report_screen.dart';

class HealthReportsScreen extends StatelessWidget {
  const HealthReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.bgColor,
      appBar: AppBar(
        backgroundColor: context.surfaceColor,
        elevation: 0,
        title: Text(
          'Reports',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [

            /// MILK REPORT
            _buildReportCard(
              context: context,
              title: 'Milk Production Report',
              subtitle: 'View Day / Week / Month Data',
              details: 'Dynamic Milk Report',
              icon: Icons.local_drink,
              color: const Color(0xFF3B82F6),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        const MilkReportDetailScreen(),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            /// INVENTORY REPORT
            _buildReportCard(
              context: context,
              title: 'Inventory Report',
              subtitle: 'Stock In / Out Summary',
              details: 'Dynamic Inventory Transactions',
              icon: Icons.inventory_2_outlined,
              color: const Color(0xFF0EA5E9),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        const InventoryReportDetailScreen(),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),

            /// COW BLOCK REPORT
            _buildReportCard(
              context: context,
              title: 'Cow Block Report',
              subtitle: 'Block-wise Cow Summary',
              details: 'View Cows by Block & Export PDF',
              icon: Icons.pets,
              color: const Color(0xFF16A34A),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        const CowBlockReportScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String details,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            blurRadius: 4,
            color: Colors.black12,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [

              /// ICON
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),

              const SizedBox(width: 12),

              /// TEXT
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      details,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: context.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
