import '../models/report_model.dart';
import 'package:flutter/material.dart';

class ReportController {
  static Future<List<ReportModel>> getReports() async {
    // 🔥 HARDCODE 7 REPORTS – NO SERVICE CALL
    return [
      ReportModel(
        title: 'Milk Production Report',
        subtitle: 'View Day / Week / Month Data',
        size: 'Dynamic Milk Report',
        icon: Icons.water_drop,
        color: const Color(0xFF3B82F6),
      ),
      ReportModel(
        title: 'Inventory Report',
        subtitle: 'Stock In / Out Summary',
        size: 'Dynamic Inventory Transactions',
        icon: Icons.inventory,
        color: const Color(0xFFF59E0B),
      ),
      ReportModel(
        title: 'Cow Block Report',
        subtitle: 'Block-wise Cow Summary',
        size: 'View Cows by Block & Export PDF',
        icon: Icons.pets,
        color: const Color(0xFF16A34A),
      ),
      ReportModel(
        title: 'Vaccination Report',
        subtitle: 'Track Vaccine Coverage',
        size: 'View vaccination schedules & completion rates',
        icon: Icons.vaccines,
        color: const Color(0xFF8B5CF6),
      ),
      ReportModel(
        title: 'Health Issues Report',
        subtitle: 'Disease & Injury Tracking',
        size: 'Monitor cow health issues & treatments',
        icon: Icons.health_and_safety,
        color: const Color(0xFFEF4444),
      ),
      ReportModel(
        title: 'Treatment Report',
        subtitle: 'Medical Treatment History',
        size: 'View all treatments & follow-ups',
        icon: Icons.medication,
        color: const Color(0xFF10B981),
      ),
      ReportModel(
        title: 'Staff Report',
        subtitle: 'Team Performance & Activity',
        size: 'Track staff attendance & performance metrics',
        icon: Icons.people,
        color: const Color(0xFF64748B),
      ),
    ];
  }
}
