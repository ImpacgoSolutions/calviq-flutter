// Opens every report screen with REAL API responses of the local test server
// (test/fixtures/report_screens_api.json — refresh with
//  `node test/tool/record_report_fixtures.js`) and checks, per screen:
//   • it builds and loads without any exception or Flutter error,
//   • it shows content (no error / "failed" message, no endless spinner),
//   • every API call it makes is a known, recorded endpoint (status 200),
//   • tapping each period filter it offers reloads the report with that filter
//     and still renders without errors.
import 'dart:convert';
import 'dart:io';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calviq/services/local_db_service.dart';

import 'package:calviq/screens/health/reports/animal_report_screen.dart';
import 'package:calviq/screens/health/reports/cow_block_detail_screen.dart';
import 'package:calviq/screens/health/reports/cow_block_report_screen.dart';
import 'package:calviq/screens/health/reports/feed_report_screen.dart';
import 'package:calviq/screens/health/reports/finance_report_screen.dart';
import 'package:calviq/screens/health/reports/health_issues_report_screen.dart';
import 'package:calviq/screens/health/reports/inventory_report_detail_screen.dart';
import 'package:calviq/screens/health/reports/milk_report_detail_screen.dart';
import 'package:calviq/screens/health/reports/reports_more_menu_screen.dart';
import 'package:calviq/screens/health/reports/reproduction_report_screen.dart';
import 'package:calviq/screens/health/reports/staff_report_screen.dart';
import 'package:calviq/screens/health/reports/treatment_report_screen.dart';
import 'package:calviq/screens/health/reports/vaccination_report_screen.dart';

/// Flutter SDK root, derived from the running flutter_tester executable.
String _flutterRoot() {
  var d = File(Platform.resolvedExecutable).parent;
  while (!Directory('${d.path}/bin/cache/artifacts/material_fonts').existsSync() && d.parent.path != d.path) {
    d = d.parent;
  }
  return d.path;
}

late Map<String, dynamic> fixtures;
final requests = <String>[];
final unknown = <String>[];

String keyOf(Uri u) {
  final q = u.queryParameters.entries
      .where((e) => e.key != 'startDate' && e.key != 'endDate')
      .map((e) => '${e.key}=${e.value}')
      .toList()
    ..sort();
  final p = u.path.replaceFirst(RegExp(r'^/api'), '');
  return q.isEmpty ? p : '$p?${q.join('&')}';
}

final mock = MockClient((req) async {
  final k = keyOf(req.url);
  requests.add(k);
  final f = fixtures[k];
  if (f == null) {
    unknown.add('${req.method} $k');
    return http.Response('{"success":false,"message":"not recorded"}', 404);
  }
  return http.Response.bytes(utf8.encode(f['body'] as String), f['status'] as int,
      headers: {'content-type': 'application/json; charset=utf-8'});
});

/// Period filter labels the report screens use (first match per value is tapped).
const filterLabels = {
  'day': ['Today', 'DAY', 'Day', 'Daily'],
  'week': ['7 Days', 'WEEK', 'Week', 'This Week', 'Weekly', 'Last 7 Days'],
  'month': ['30 Days', 'MONTH', 'Month', 'This Month', 'Monthly'],
  'year': ['YEAR', 'Year', 'This Year', 'Yearly'],
};

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget host(Widget screen) => EasyLocalization(
      supportedLocales: const [Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      startLocale: const Locale('en'),
      useOnlyLangCode: true,
      child: Builder(
        builder: (context) => MaterialApp(
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          home: screen,
        ),
      ),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LocalDbService.disabledForTesting = true; // no SQLite in widget tests
    SharedPreferences.setMockInitialValues({'admin_id': 'a', 'logged_in_user_id': 'u'});
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token', 'user_role': 'admin'});
    await EasyLocalization.ensureInitialized();
    // Real fonts (the default test font draws wide squares and fakes overflows).
    // "Inter" (app theme) is not bundled, so phones render it with Roboto too.
    final fonts = '${Platform.environment['FLUTTER_ROOT'] ?? _flutterRoot()}/bin/cache/artifacts/material_fonts';
    for (final family in ['Roboto', 'Inter']) {
      final loader = FontLoader(family);
      for (final w in ['regular', 'medium', 'bold', 'light', 'black', 'italic']) {
        final f = File('$fonts/roboto-$w.ttf');
        if (f.existsSync()) loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(File('$fonts/materialicons-regular.otf').readAsBytesSync())));
    await icons.load();
    fixtures = jsonDecode(File('test/fixtures/report_screens_api.json').readAsStringSync()) as Map<String, dynamic>;
  });

  String blockId() => (fixtures['_meta'] as Map)['blockId'] as String;
  final screens = <String, Widget Function()>{
    'Reports menu': () => const ReportsMoreScreen(),
    'Milk report': () => const MilkReportDetailScreen(),
    'Animal report': () => const AnimalReportScreen(),
    'Cow / block report': () => const CowBlockReportScreen(),
    'Block detail': () => CowBlockDetailScreen(blockId: blockId(), blockName: 'Block'),
    'Feed report': () => const FeedReportScreen(),
    'Finance report': () => const FinanceReportScreen(),
    'Health issues report': () => const HealthIssuesReportScreen(),
    'Inventory report': () => const InventoryReportDetailScreen(),
    'Reproduction report': () => const ReproductionReportScreen(),
    'Staff report': () => const StaffReportScreen(),
    'Treatment report': () => const TreatmentReportScreen(),
    'Vaccination report': () => const VaccinationReportScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: loads real data, filters work, no errors', (tester) async {
      // common phone: 360 × 800 logical pixels
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      requests.clear();
      unknown.clear();
      final errors = <String>[];
      final oldOnError = FlutterError.onError;
      FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);
      try {
      await http.runWithClient(() async {
        // EasyLocalization reads assets/translations with real I/O: build in real time
        await tester.runAsync(() async {
          await tester.pumpWidget(host(entry.value()));
          for (var i = 0; i < 20 && find.byType(MaterialApp).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            await tester.pump();
          }
        });
        expect(find.byType(MaterialApp), findsOneWidget, reason: 'translations did not load');
        await settle(tester);

        void check(String stage) {
          expect(tester.takeException(), isNull, reason: '$stage: exception');
          expect(errors, isEmpty, reason: '$stage: Flutter errors');
          expect(unknown, isEmpty, reason: '$stage: calls not in fixtures');
          expect(find.textContaining(RegExp(r'Failed to|Exception|Something went wrong', caseSensitive: false)), findsNothing,
              reason: '$stage: error message on screen');
          expect(find.byType(CircularProgressIndicator), findsNothing, reason: '$stage: still loading');
          expect(find.byType(Text), findsWidgets, reason: '$stage: no content');
        }

        check('first load');
        final firstCalls = requests.toSet().toList();
        final tapped = <String>[];

        // Tap every period filter the screen offers; each must reload with that filter.
        for (final f in filterLabels.entries) {
          final label = f.value.firstWhere((l) => find.text(l).evaluate().isNotEmpty, orElse: () => '');
          if (label.isEmpty) continue;
          tapped.add(label);
          final before = requests.length;
          await tester.tap(find.text(label).first, warnIfMissed: false);
          await settle(tester);
          check('filter "$label"');
          final reloaded = requests.skip(before).any((r) => r.contains('filter=${f.key}'));
          expect(reloaded, isTrue, reason: 'filter "$label" did not reload with filter=${f.key} (requests: ${requests.skip(before).toList()})');
        }
        // ignore: avoid_print
        print('  ✓ ${entry.key}: ${firstCalls.length} API call(s) ${firstCalls.join(", ")}'
            '${tapped.isEmpty ? "" : " | filters tapped: ${tapped.join(", ")}"}');
      }, () => mock);
      } finally {
        FlutterError.onError = oldOnError;
      }
    });
  }
}
