// lib/app.dart

import 'package:calviq/screens/herd/herd_dashboard_screen.dart';
import 'package:calviq/screens/herd/enhanced_cow_profile_screen.dart';
import 'package:calviq/screens/herd/enhanced_calf_profile_screen.dart';
import 'package:calviq/screens/health_management_screen.dart';
import 'package:calviq/screens/health/add_treatment_screen.dart';
import 'package:calviq/screens/health/vet_visit_screen.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

// Existing Screens
import 'screens/dashboard_screen.dart';
import 'screens/cow_list_screen.dart';
import 'screens/block_management_screen.dart';


final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: [

    /// DASHBOARD
    GoRoute(
      path: '/',
      builder: (context, state) => const DashboardScreen(),
    ),

    /// COW LIST
    GoRoute(
      path: '/cows',
      builder: (context, state) => const CowListScreen(),
    ),

    /// BLOCK MANAGEMENT
    GoRoute(
      path: '/blocks',
      builder: (context, state) => const BlockManagementScreen(),
    ),

    /// HERD DASHBOARD
    GoRoute(
      path: '/herd-dashboard',
      builder: (context, state) => const HerdDashboardScreen(),
    ),

    /// ENHANCED COW PROFILE
    GoRoute(
  path: '/cow/:id',
  builder: (context, state) {
    final cowId = state.pathParameters['id']!;
    return EnhancedCowProfileScreen(
      cowId: cowId,
    );
  },
),

    /// ENHANCED CALF PROFILE
    GoRoute(
      path: '/calf/:id',
      builder: (context, state) {
        final calfId = state.pathParameters['id']!;
        return EnhancedCalfProfileScreen(calfId: calfId);
      },
    ),

    /// HEALTH MANAGEMENT HUB
    GoRoute(
      path: '/health',
      builder: (context, state) => const HealthManagementScreen(),
    ),

    /// ADD TREATMENT
    GoRoute(
      path: '/health/add-treatment',
      builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return AddTreatmentScreen(
          animalId: extra?['animalId'] as String?,
          animalType: extra?['animalType'] as String?,
        );
      },
    ),

    /// VET VISITS
    GoRoute(
      path: '/health/vet-visits',
      builder: (context, state) => const VetVisitScreen(),
    ),
  ],
);

class DairyFarmApp extends StatelessWidget {
  const DairyFarmApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'DFMS',
      debugShowCheckedModeBanner: false,
      routerConfig: appRouter,

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),

        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          centerTitle: false,
        ),

        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}