// import 'package:CFMS/screens/health/reports/reports_more_menu_screen.dart';
// import 'package:CFMS/screens/more/LicenseScreen.dart';
// import 'package:CFMS/screens/more/privacy_policy_screen.dart';
// //import 'package:CFMS/screens/more/reports_screen.dart';
// import 'package:CFMS/screens/more/terms_conditions_screen.dart';
// import 'package:CFMS/screens/more/user_profile_screen.dart';
// import 'package:flutter/material.dart';
// import 'package:go_router/go_router.dart';
// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:CFMS/screens/login.dart';
// import 'package:CFMS/screens/dashboard_screen.dart';
// import 'package:CFMS/screens/milk_logging_screen.dart';
// import 'package:CFMS/screens/health_entry_screen.dart';
// import 'package:CFMS/screens/inventoryscreen.dart';
// import 'package:CFMS/screens/block_management_screen.dart';
// import 'package:CFMS/screens/cow_list_screen.dart';
// import 'package:CFMS/screens/daily_entry_screen.dart';
// import 'package:CFMS/screens/health_management_screen.dart';
// import 'package:CFMS/screens/more_menu_screen.dart';
// import 'package:CFMS/screens/cow_profile_screen.dart';
// import 'package:CFMS/screens/add_cow_screen.dart';
// import 'package:CFMS/screens/more/add_staff_screen.dart';

// // Health screens
// import 'package:CFMS/screens/health/report_issue_screen.dart';
// import 'package:CFMS/screens/health/add_treatment_screen.dart';
// import 'package:CFMS/screens/health/vaccination_schedule_screen.dart';
// import 'package:CFMS/screens/health/task_detail_screen.dart';
// import 'package:CFMS/screens/health/activity_detail_screen.dart';

// // More screens
// import 'package:CFMS/screens/more/block_management_screen.dart' as more_screens;
// import 'package:CFMS/screens/more/inventory_stock_screen.dart';
// import 'package:CFMS/screens/more/staff_management_screen.dart';
// import 'package:CFMS/screens/more/settings_screen.dart';
// import 'package:CFMS/screens/more/qr_scanner_screen.dart';
// import 'package:CFMS/screens/more/help_center_screen.dart';
// import 'package:CFMS/screens/more/about_screen.dart';

// // Report screen (with 7 reports)
// //import 'package:CFMS/screens/health/reports_more_screen.dart';

// // Models & widgets
// import 'package:CFMS/models/health_models.dart';
// import 'package:CFMS/widgets/root_scaffold.dart';
// import 'package:CFMS/screens/more/add_inventory_item_screen.dart';
// import 'package:CFMS/services/auth/auth_service.dart';

// final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

// Future<bool> isUserLoggedIn() async {
//   try {
//     final prefs = await SharedPreferences.getInstance();
//     return prefs.getBool('isLoggedIn') ?? false;
//   } catch (e) {
//     print('Error checking login status: $e');
//     return false;
//   }
// }

// Future<void> logoutUser() async {
//   try {
//     final prefs = await SharedPreferences.getInstance();
//     await prefs.remove('isLoggedIn');
//     await prefs.remove('userData');
//     print('✅ User logged out from router');
//   } catch (e) {
//     print('❌ Error during logout in router: $e');
//   }
// }

// final GoRouter router = GoRouter(
//   navigatorKey: rootNavigatorKey,
//   initialLocation: '/login',
//   debugLogDiagnostics: true,
//   redirect: (BuildContext context, GoRouterState state) async {
//     try {
//       final prefs = await SharedPreferences.getInstance();
//       final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
//       final isGoingToLogin = state.matchedLocation == '/login';

//       // Restrict staff from accessing staff management screens
//       final isStaffManagement =
//           state.matchedLocation.startsWith('/more/staff-management') ||
//               state.matchedLocation == '/more/add-staff';
//       if (isStaffManagement && isLoggedIn) {
//         final role = await AuthService.getUserRole();
//         if (role != 'admin') {
//           print(
//               '🚫 Staff user attempted to access Staff Management. Redirecting.');
//           return '/';
//         }
//       }

//       if (!isLoggedIn && !isGoingToLogin) {
//         print('   ↪️ Redirecting to login (not logged in)');
//         return '/login';
//       }

//       if (isLoggedIn && isGoingToLogin) {
//         print('   ↪️ Redirecting to home (already logged in)');
//         return '/';
//       }

//       print('   ✅ No redirect needed');
//       return null;
//     } catch (e) {
//       print('❌ Error in router redirect: $e');
//       return '/login';
//     }
//   },
//   routes: [
//     // Login screen
//     GoRoute(
//       path: '/login',
//       name: 'login',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const LoginScreen(),
//       ),
//     ),
//     // User Profile
//     GoRoute(
//       path: '/user-profile',
//       name: 'user-profile',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const UserProfileScreen(),
//       ),
//     ),
//     // Main app shell
//     ShellRoute(
//       builder: (context, state, child) => RootScaffold(
//         child: child,
//         location: state.uri.toString(),
//       ),
//       routes: [
//         GoRoute(
//           path: '/',
//           pageBuilder: (context, state) =>
//               const NoTransitionPage(child: DashboardScreen()),
//         ),
//         GoRoute(
//           path: '/cows',
//           pageBuilder: (context, state) =>
//               const NoTransitionPage(child: CowListScreen()),
//         ),
//         GoRoute(
//           path: '/health',
//           pageBuilder: (context, state) =>
//               const NoTransitionPage(child: HealthManagementScreen()),
//         ),
//         GoRoute(
//           path: '/more',
//           pageBuilder: (context, state) =>
//               const NoTransitionPage(child: MoreMenuScreen()),
//         ),
//         GoRoute(
//           path: '/entry',
//           pageBuilder: (context, state) =>
//               const NoTransitionPage(child: DailyEntryScreen()),
//         ),
//       ],
//     ),
//     // License screen
//     GoRoute(
//       path: '/license',
//       name: 'license',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const LicenseScreen(),
//       ),
//     ),
//     // Health sub‑screens
//     GoRoute(
//       path: '/health/report-issue',
//       name: 'report-issue',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const ReportIssueScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/health/add-treatment',
//       name: 'add-treatment',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const AddTreatmentScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/health/vaccination',
//       name: 'vaccination',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const VaccinationScheduleScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/health/task-detail',
//       name: 'task-detail',
//       pageBuilder: (context, state) {
//         final task = state.extra as Task?;
//         return MaterialPage(
//           key: state.pageKey,
//           child: TaskDetailScreen(task: task!),
//         );
//       },
//     ),
//     GoRoute(
//       path: '/health/activity-detail',
//       name: 'activity-detail',
//       pageBuilder: (context, state) {
//         final activity = state.extra as Activity?;
//         return MaterialPage(
//           key: state.pageKey,
//           child: ActivityDetailScreen(activity: activity!),
//         );
//       },
//     ),
//     // Reports route – NOW USING ReportsMoreScreen (7 reports)
//     GoRoute(
//       path: '/health/reports',
//       name: 'reports',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const ReportsMoreScreen(),
//       ),
//     ),
//     // More menu sub‑screens
//     GoRoute(
//       path: '/more/block-management',
//       name: 'block-management-more',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const more_screens.BlockManagementMoreScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/inventory-stock',
//       name: 'inventory-stock',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const InventoryStockScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/inventory-add',
//       name: 'inventory-add',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const AddInventoryItemScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/staff-management',
//       name: 'staff-management',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const StaffManagementScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/add-staff',
//       name: 'add-staff',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const AddStaffScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/settings',
//       name: 'settings',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const SettingsScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/qr-scanner',
//       name: 'qr-scanner',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const QRScannerScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/help-center',
//       name: 'help-center',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const HelpCenterScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/more/about',
//       name: 'about',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const AboutScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/privacy-policy',
//       builder: (context, state) => const PrivacyPolicyScreen(),
//     ),

//     GoRoute(
//       path: '/terms',
//       builder: (context, state) => const TermsConditionsScreen(),
//     ),
//     // Cow routes
//     GoRoute(
//       path: '/cow/:cowId',
//       name: 'cow-profile',
//       pageBuilder: (context, state) {
//         final cowId = state.pathParameters['cowId'] ?? '';
//         return MaterialPage(
//           key: state.pageKey,
//           child: CowProfileScreen(cowId: cowId),
//         );
//       },
//     ),
//     GoRoute(
//       path: '/add-cow',
//       name: 'add-cow',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const AddCowScreen(),
//       ),
//     ),
//     // Other full‑screen routes
//     GoRoute(
//       path: '/log-milk',
//       name: 'log-milk',
//       parentNavigatorKey: rootNavigatorKey, // 🔥 ADD THIS
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const MilkLoggingScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/inventory',
//       name: 'inventory',
//       pageBuilder: (context, state) => MaterialPage(
//         key: state.pageKey,
//         child: const InventoryScreen(),
//       ),
//     ),
//     GoRoute(
//       path: '/block-management',
//       name: 'block-management',
//       pageBuilder: (context, state) {
//         final extra = state.extra as Map<String, dynamic>?;
//         return MaterialPage(
//           key: state.pageKey,
//           child: BlockManagementScreen(
//             highlightBlockId: extra?['blockId'],
//           ),
//         );
//       },
//     ),
//   ],
// );
import 'package:calviq/screens/health/reports/reports_more_menu_screen.dart';
import 'package:calviq/screens/health/reports/resolve_issue_screen.dart';
import 'package:calviq/screens/more/LicenseScreen.dart';
import 'package:calviq/screens/more/privacy_policy_screen.dart';
import 'package:calviq/screens/more/terms_conditions_screen.dart';
import 'package:calviq/screens/more/user_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calviq/screens/login.dart';
import 'package:calviq/screens/dashboard_screen.dart';
import 'package:calviq/screens/milk_logging_screen.dart';
import 'package:calviq/screens/inventoryscreen.dart';
import 'package:calviq/screens/block_management_screen.dart';
import 'package:calviq/screens/cow_list_screen.dart';
import 'package:calviq/screens/daily_entry_screen.dart';
import 'package:calviq/screens/health_management_screen.dart';
import 'package:calviq/screens/more_menu_screen.dart';
import 'package:calviq/screens/add_cow_screen.dart';
import 'package:calviq/screens/add_calf_screen.dart';
import 'package:calviq/screens/more/add_staff_screen.dart';

// Health screens
import 'package:calviq/screens/health/report_issue_screen.dart';
import 'package:calviq/screens/health/add_treatment_screen.dart';
import 'package:calviq/screens/health/vaccination_schedule_screen.dart';
import 'package:calviq/screens/health/task_detail_screen.dart';
import 'package:calviq/screens/health/activity_detail_screen.dart';
import 'package:calviq/screens/health/vet_visit_screen.dart';
import 'package:calviq/screens/health/health_issues_screen.dart';
import 'package:calviq/screens/health/treatment_history_screen.dart';

// More screens
import 'package:calviq/screens/more/block_management_screen.dart' as more_screens;
import 'package:calviq/screens/more/inventory_stock_screen.dart';
import 'package:calviq/screens/more/subscription_expired_screen.dart';
import 'package:calviq/screens/more/staff_management_screen.dart';
import 'package:calviq/screens/more/settings_screen.dart';
import 'package:calviq/screens/more/qr_scanner_screen.dart';
import 'package:calviq/screens/more/help_center_screen.dart';
import 'package:calviq/screens/more/about_screen.dart';
import 'package:calviq/screens/more/delete_account_screen.dart';

// Report screen (with 7 reports)
//import 'package:calviq/screens/health/reports_more_screen.dart';

// Models & widgets
import 'package:calviq/models/health_models.dart';
import 'package:calviq/widgets/root_scaffold.dart';
import 'package:calviq/screens/more/add_inventory_item_screen.dart';
import 'package:calviq/services/auth/auth_service.dart';

import 'package:calviq/screens/herd/herd_dashboard_screen.dart';
import 'package:calviq/screens/herd/enhanced_cow_profile_screen.dart';
import 'package:calviq/screens/herd/enhanced_calf_profile_screen.dart';
import 'package:calviq/screens/herd/alerts_screen.dart';
import 'package:calviq/screens/herd/reproduction_screen.dart';
import 'package:calviq/screens/milk/milk_dashboard_screen.dart';
import 'package:calviq/screens/milk/lactation_curve_screen.dart';
import 'package:calviq/screens/milk/bulk_tank_screen.dart';
import 'package:calviq/screens/milk/milk_quality_screen.dart';
import 'package:calviq/screens/milk/yield_vs_cost_screen.dart';

// Feed & Nutrition screens
import 'package:calviq/screens/feed/feed_nutrition_screen.dart';
import 'package:calviq/screens/feed/tmr_ration_screen.dart';
import 'package:calviq/screens/feed/pasture_management_screen.dart';
import 'package:calviq/screens/feed/feed_inventory_screen.dart';
import 'package:calviq/screens/feed/feed_cost_screen.dart';
import 'package:calviq/screens/feed/forage_supplement_screen.dart';
import 'package:calviq/screens/feed/nutritionist_screen.dart';
import 'package:calviq/screens/finance/finance_screen.dart';
import 'package:calviq/screens/finance/income_expense_screen.dart';
import 'package:calviq/screens/finance/cost_per_cow_screen.dart';
import 'package:calviq/screens/finance/milk_income_screen.dart';
import 'package:calviq/screens/finance/cash_flow_screen.dart';
import 'package:calviq/screens/finance/custom_reports_screen.dart';

// Compliance screens
import 'package:calviq/screens/compliance/compliance_screen.dart';
import 'package:calviq/screens/compliance/withdrawal_period_screen.dart';
import 'package:calviq/screens/compliance/movement_register_screen.dart';
import 'package:calviq/screens/compliance/audit_export_screen.dart';

// Task Manager screen
import 'package:calviq/screens/tasks/task_manager_screen.dart';

// Breeding screens
import 'package:calviq/screens/breeding/bull_management_screen.dart';
import 'package:calviq/screens/breeding/insemination_log_screen.dart';
import 'package:calviq/screens/breeding/heat_detection_screen.dart';

// Herd management screens
import 'package:calviq/screens/herd/dry_cow_screen.dart';
import 'package:calviq/screens/herd/calving_records_screen.dart';
import 'package:calviq/screens/herd/bcs_screen.dart';

// Health screens (additional)
import 'package:calviq/screens/health/mastitis_screen.dart';

// Staff screens
import 'package:calviq/screens/staff/attendance_screen.dart';
import 'package:calviq/screens/staff/payroll_screen.dart';

// Reports screens
import 'package:calviq/screens/reports/pdf_reports_screen.dart';

// Breeding additional
import 'package:calviq/screens/breeding/pregnancy_scan_screen.dart';

// Herd additional
import 'package:calviq/screens/herd/calving_calendar_screen.dart';

// Milk additional
import 'package:calviq/screens/milk/cow_scc_screen.dart';

// Maintenance
import 'package:calviq/screens/maintenance/equipment_screen.dart';

// Farm
import 'package:calviq/screens/farm/water_management_screen.dart';

// Field / Quick Event
import 'package:calviq/screens/field/quick_event_screen.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Future<bool> isUserLoggedIn() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  } catch (_) {
    return false;
  }
}

Future<void> logoutUser() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('isLoggedIn');
    await prefs.remove('userData');
  } catch (_) {}
}

final GoRouter router = GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: '/login',
  debugLogDiagnostics: true,
  redirect: (BuildContext context, GoRouterState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      final isGoingToLogin = state.matchedLocation == '/login';

      // 🔥 Restrict staff access (UNCHANGED)
      final isStaffManagement =
          state.matchedLocation.startsWith('/more/staff-management') ||
              state.matchedLocation == '/more/add-staff';

      if (isStaffManagement && isLoggedIn) {
        final role = await AuthService.getUserRole();
        if (role != 'admin') return '/';
      }

      if (!isLoggedIn) {
        if (!isGoingToLogin) return '/login';
        return null;
      }

      if (isLoggedIn && isGoingToLogin) return '/';

      return null;
    } catch (_) {
      return '/login';
    }
  },
  routes: [
    // Login screen
    GoRoute(
      path: '/login',
      name: 'login',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const LoginScreen(),
      ),
    ),
    // User Profile
    GoRoute(
      path: '/user-profile',
      name: 'user-profile',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const UserProfileScreen(),
      ),
    ),
    // Main app shell
    ShellRoute(
      builder: (context, state, child) => RootScaffold(
        location: state.uri.toString(),
        child: child,
      ),
      routes: [
        GoRoute(
          path: '/',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: DashboardScreen()),
        ),
        GoRoute(
          path: '/cows',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: CowListScreen()),
        ),
        GoRoute(
          path: '/health',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: HealthManagementScreen()),
        ),
        GoRoute(
          path: '/more',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: MoreMenuScreen()),
        ),
        GoRoute(
          path: '/entry',
          pageBuilder: (context, state) =>
              const NoTransitionPage(child: DailyEntryScreen()),
        ),
      ],
    ),
    // License screen
    GoRoute(
      path: '/license',
      name: 'license',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const LicenseScreen(),
      ),
    ),
    // Health sub‑screens
    GoRoute(
      path: '/health/report-issue',
      name: 'report-issue',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const ReportIssueScreen(),
      ),
    ),
    GoRoute(
      path: '/health/add-treatment',
      name: 'add-treatment',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AddTreatmentScreen(),
      ),
    ),
    GoRoute(
      path: '/health/vaccination',
      name: 'vaccination',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const VaccinationScheduleScreen(),
      ),
    ),
    GoRoute(
      path: '/health/task-detail',
      name: 'task-detail',
      pageBuilder: (context, state) {
        final task = state.extra as Task?;
        return MaterialPage(
          key: state.pageKey,
          child: TaskDetailScreen(task: task!),
        );
      },
    ),
    GoRoute(
      path: '/health/activity-detail',
      name: 'activity-detail',
      pageBuilder: (context, state) {
        final activity = state.extra as Activity?;
        return MaterialPage(
          key: state.pageKey,
          child: ActivityDetailScreen(activity: activity!),
        );
      },
    ),
    // Reports route – NOW USING ReportsMoreScreen (7 reports)
    GoRoute(
      path: '/health/reports',
      name: 'reports',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const ReportsMoreScreen(),
      ),
    ),
    GoRoute(
      path: '/health/vet-visits',
      name: 'vet-visits',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const VetVisitScreen(),
      ),
    ),
    GoRoute(
      path: '/health/issues',
      name: 'health-issues',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const HealthIssuesScreen(),
      ),
    ),
    GoRoute(
      path: '/health/treatment-history',
      name: 'treatment-history',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const TreatmentHistoryScreen(),
      ),
    ),
    // More menu sub‑screens
    GoRoute(
      path: '/more/block-management',
      name: 'block-management-more',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const more_screens.BlockManagementMoreScreen(),
      ),
    ),
    GoRoute(
      path: '/more/inventory-stock',
      name: 'inventory-stock',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const InventoryStockScreen(),
      ),
    ),
    // GoRoute(
    //   path: '/calf/:id',
    //   builder: (context, state) => CalfDetailScreen(
    //     calfId: state.pathParameters['id']!,
    //   ),
    // ),
    GoRoute(
  name: 'calf-profile',
  path: '/calf/:calfId',
  builder: (context, state) {
    final calfId = state.pathParameters['calfId'];

    if (calfId == null || calfId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Error')),
        body: const Center(child: Text('Invalid calf ID')),
      );
    }

    return EnhancedCalfProfileScreen(
      calfId: calfId,
    );
  },
),
    GoRoute(
      path: '/resolve-issue',
      builder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        if (extra == null) {
          return const Scaffold(
            body: Center(child: Text('Missing issue data')),
          );
        }
        return ResolveIssueScreen(
          issueId: extra['issueId'],
          cowTag: extra['cowTag'],
          issueType: extra['issueType'],
        );
      },
    ),
    GoRoute(
      path: '/more/inventory-add',
      name: 'inventory-add',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: AddInventoryScreen(
          onItemAdded: (_) {}, // no-op when navigated standalone
        ),
      ),
    ),
    GoRoute(
      path: '/more/staff-management',
      name: 'staff-management',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const StaffManagementScreen(),
      ),
    ),
    GoRoute(
      path: '/more/add-staff',
      name: 'add-staff',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AddStaffScreen(),
      ),
    ),
    GoRoute(
      path: '/more/settings',
      name: 'settings',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const SettingsScreen(),
      ),
    ),
    GoRoute(
      path: '/more/qr-scanner',
      name: 'qr-scanner',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const QRScannerScreen(),
      ),
    ),
    GoRoute(
      path: '/quick-event',
      name: 'quick-event',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const QuickEventScreen(),
      ),
    ),
    GoRoute(
      path: '/more/help-center',
      name: 'help-center',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const HelpCenterScreen(),
      ),
    ),
    GoRoute(
  path: '/herd-dashboard',
  name: 'herd-dashboard',
  pageBuilder: (context, state) => MaterialPage(
    key: state.pageKey,
    child: const HerdDashboardScreen(),
  ),
),
    GoRoute(
  path: '/herd/reproduction',
  name: 'reproduction',
  parentNavigatorKey: rootNavigatorKey,
  pageBuilder: (context, state) => MaterialPage(
    key: state.pageKey,
    child: const ReproductionScreen(),
  ),
),
    GoRoute(
  path: '/alerts',
  name: 'alerts',
  pageBuilder: (context, state) => MaterialPage(
    key: state.pageKey,
    child: const AlertsScreen(),
  ),
),
    GoRoute(
      path: '/more/about',
      name: 'about',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AboutScreen(),
      ),
    ),
    GoRoute(
      path: '/more/delete-account',
      name: 'delete-account',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const DeleteAccountScreen(),
      ),
    ),
    GoRoute(
      path: '/privacy-policy',
      builder: (context, state) => const PrivacyPolicyScreen(),
    ),

    GoRoute(
      path: '/terms',
      builder: (context, state) => const TermsConditionsScreen(),
    ),
    // Cow routes
    GoRoute(
  path: '/cow/:cowId',
  name: 'cow-profile',
  pageBuilder: (context, state) {
    final cowId = state.pathParameters['cowId'] ?? '';

    if (cowId.isEmpty) {
      return MaterialPage(
        key: state.pageKey,
        child: const Scaffold(
          body: Center(child: Text('Invalid cow ID')),
        ),
      );
    }

    return MaterialPage(
      key: state.pageKey,
      child: EnhancedCowProfileScreen(
        cowId: cowId,
      ),
    );
  },
),
    GoRoute(
      path: '/add-cow',
      name: 'add-cow',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AddCowScreen(),
      ),
    ),
    GoRoute(
      path: '/add-calf',
      name: 'add-calf',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AddCalfScreen(),
      ),
    ),
    // Other full‑screen routes
    GoRoute(
      path: '/log-milk',
      name: 'log-milk',
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MilkLoggingScreen(),
      ),
    ),
    GoRoute(
      path: '/milk-dashboard',
      name: 'milk-dashboard',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MilkDashboardScreen(),
      ),
    ),
    GoRoute(
      path: '/milk/lactation-curve',
      name: 'lactation-curve',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const LactationCurveScreen(),
      ),
    ),
    GoRoute(
      path: '/milk/bulk-tank',
      name: 'bulk-tank',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const BulkTankScreen(),
      ),
    ),
    GoRoute(
      path: '/milk/quality',
      name: 'milk-quality',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MilkQualityScreen(),
      ),
    ),
    GoRoute(
      path: '/milk/yield-vs-cost',
      name: 'yield-vs-cost',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const YieldVsCostScreen(),
      ),
    ),
    GoRoute(
      path: '/inventory',
      name: 'inventory',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const InventoryScreen(),
      ),
    ),
    GoRoute(
      path: '/block-management',
      name: 'block-management',
      pageBuilder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return MaterialPage(
          key: state.pageKey,
          child: BlockManagementScreen(
            highlightBlockId: extra?['blockId'],
          ),
        );
      },
    ),
    // Feed & Nutrition routes
    GoRoute(
      path: '/feed',
      name: 'feed',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const FeedNutritionScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/ration',
      name: 'feed-ration',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const TmrRationScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/pasture',
      name: 'feed-pasture',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const PastureManagementScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/inventory',
      name: 'feed-inventory',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const FeedInventoryScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/cost',
      name: 'feed-cost',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const FeedCostScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/forages',
      name: 'feed-forages',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const ForageSupplementScreen(),
      ),
    ),
    GoRoute(
      path: '/feed/nutritionist',
      name: 'feed-nutritionist',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const NutritionistScreen(),
      ),
    ),
    // Finance & Analytics routes
    GoRoute(
      path: '/finance',
      name: 'finance',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const FinanceScreen(),
      ),
    ),
    GoRoute(
      path: '/finance/transactions',
      name: 'finance-transactions',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const IncomeExpenseScreen(),
      ),
    ),
    GoRoute(
      path: '/finance/cost-per-cow',
      name: 'finance-cost-per-cow',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CostPerCowScreen(),
      ),
    ),
    GoRoute(
      path: '/finance/milk-income',
      name: 'finance-milk-income',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MilkIncomeScreen(),
      ),
    ),
    GoRoute(
      path: '/finance/cash-flow',
      name: 'finance-cash-flow',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CashFlowScreen(),
      ),
    ),
    GoRoute(
      path: '/finance/reports',
      name: 'finance-reports',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CustomReportsScreen(),
      ),
    ),
    // Compliance routes
    GoRoute(
      path: '/compliance',
      name: 'compliance',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const ComplianceScreen(),
      ),
    ),
    GoRoute(
      path: '/compliance/withdrawals',
      name: 'withdrawal-periods',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const WithdrawalPeriodScreen(),
      ),
    ),
    GoRoute(
      path: '/compliance/movements',
      name: 'movement-register',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MovementRegisterScreen(),
      ),
    ),
    GoRoute(
      path: '/compliance/audit-export',
      name: 'audit-export',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AuditExportScreen(),
      ),
    ),
    // Task Manager route
    GoRoute(
      path: '/tasks',
      name: 'task-manager',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const TaskManagerScreen(),
      ),
    ),
    // Breeding routes
    GoRoute(
      path: '/herd/bulls',
      name: 'bull-management',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const BullManagementScreen(),
      ),
    ),
    GoRoute(
      path: '/breeding/insemination',
      name: 'insemination-log',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const InseminationLogScreen(),
      ),
    ),
    // Dry cow management
    GoRoute(
      path: '/herd/dry-cows',
      name: 'dry-cows',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const DryCowScreen(),
      ),
    ),
    // Staff attendance
    GoRoute(
      path: '/staff/attendance',
      name: 'staff-attendance',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const AttendanceScreen(),
      ),
    ),
    // Heat detection
    GoRoute(
      path: '/breeding/heat-detection',
      name: 'heat-detection',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const HeatDetectionScreen(),
      ),
    ),
    // Calving records
    GoRoute(
      path: '/herd/calvings',
      name: 'calving-records',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CalvingRecordsScreen(),
      ),
    ),
    // Body condition scoring
    GoRoute(
      path: '/herd/bcs',
      name: 'bcs',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const BcsScreen(),
      ),
    ),
    // Mastitis records
    GoRoute(
      path: '/health/mastitis',
      name: 'mastitis',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const MastitisScreen(),
      ),
    ),
    // Pregnancy scan
    GoRoute(
      path: '/breeding/pregnancy-scan',
      name: 'pregnancy-scan',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const PregnancyScanScreen(),
      ),
    ),
    // Calving calendar
    GoRoute(
      path: '/herd/calving-calendar',
      name: 'calving-calendar',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CalvingCalendarScreen(),
      ),
    ),
    // Staff payroll
    GoRoute(
      path: '/staff/payroll',
      name: 'staff-payroll',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const PayrollScreen(),
      ),
    ),
    // PDF reports
    GoRoute(
      path: '/reports/pdf',
      name: 'pdf-reports',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const PdfReportsScreen(),
      ),
    ),
    // Individual Cow SCC
    GoRoute(
      path: '/milk/cow-scc',
      name: 'cow-scc',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const CowSccScreen(),
      ),
    ),
    // Equipment maintenance
    GoRoute(
      path: '/maintenance/equipment',
      name: 'equipment-maintenance',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const EquipmentScreen(),
      ),
    ),
    // Water management
    GoRoute(
      path: '/farm/water',
      name: 'water-management',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const WaterManagementScreen(),
      ),
    ),
    GoRoute(
      path: '/subscription-expired',
      name: 'subscription-expired',
      pageBuilder: (context, state) => MaterialPage(
        key: state.pageKey,
        child: const SubscriptionExpiredScreen(),
      ),
    ),
  ],
);
