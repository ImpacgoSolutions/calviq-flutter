// "Unsent saves" screen + offline banner in all 16 app languages:
//   • every sync_* text is translated (no raw key on screen, no missing key),
//   • retry / discard work from the screen,
//   • no exception; no layout overflow (checked with real Roboto for Latin scripts;
//     the test has no fonts for Devanagari/Tamil/Telugu/Kannada/Arabic/Chinese).
import 'dart:convert';
import 'dart:io';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:calviq/screens/sync/pending_sync_screen.dart';
import 'package:calviq/services/sync_service.dart';

class _Store implements SyncStore {
  final ops = <Map<String, dynamic>>[];
  @override
  Future<void> enqueue(String m, String e, dynamic p, String k) async {}
  @override
  Future<List<Map<String, dynamic>>> pendingOps() async => [];
  @override
  Future<List<Map<String, dynamic>>> allOps() async => ops.map((o) => Map<String, dynamic>.from(o)).toList();
  @override
  Future<void> deleteOp(int id) async => ops.removeWhere((o) => o['id'] == id);
  @override
  Future<void> markFailed(int id, String e) async {}
  @override
  Future<void> recordAttempt(int id, String e) async {}
  @override
  Future<void> setIdemKey(int id, String k) async {}
  @override
  Future<void> resetForRetry(int id, String k) async =>
      ops.firstWhere((o) => o['id'] == id)..['status'] = 'pending'..['last_error'] = null;
  @override
  Future<int> pendingCount() async => ops.where((o) => o['status'] == 'pending').length;
  @override
  Future<int> failedCount() async => ops.where((o) => o['status'] == 'failed').length;
  @override
  Future<void> invalidateCache(String p) async {}
}

const langs = ['en', 'ar', 'de', 'es', 'fr', 'hi', 'it', 'kn', 'mr', 'nl', 'pt', 'sw', 'ta', 'te', 'tr', 'zh'];
const latin = {'en', 'de', 'es', 'fr', 'it', 'nl', 'pt', 'sw', 'tr'};

String _flutterRoot() {
  var d = File(Platform.resolvedExecutable).parent;
  while (!Directory('${d.path}/bin/cache/artifacts/material_fonts').existsSync() && d.parent.path != d.path) {
    d = d.parent;
  }
  return d.path;
}

void main() {
  late Map<String, dynamic> en;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final fonts = '${_flutterRoot()}/bin/cache/artifacts/material_fonts';
    for (final family in ['Roboto', 'Inter']) {
      final l = FontLoader(family);
      for (final w in ['regular', 'medium', 'bold']) {
        l.addFont(Future.value(ByteData.sublistView(File('$fonts/roboto-$w.ttf').readAsBytesSync())));
      }
      await l.load();
    }
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(File('$fonts/materialicons-regular.otf').readAsBytesSync()))))
        .load();
    en = jsonDecode(File('assets/translations/en.json').readAsStringSync()) as Map<String, dynamic>;
  });

  test('every language file has every sync_* key with the same {} placeholders', () {
    final keys = en.keys.where((k) => k.startsWith('sync_')).toList();
    expect(keys.length, greaterThanOrEqualTo(51));
    for (final l in langs) {
      final j = jsonDecode(File('assets/translations/$l.json').readAsStringSync()) as Map<String, dynamic>;
      for (final k in keys) {
        expect(j[k], isA<String>(), reason: '$l.json is missing $k');
        expect('{}'.allMatches(j[k] as String).length, '{}'.allMatches(en[k] as String).length,
            reason: '$l.json $k has a different number of {} placeholders');
      }
    }
  });

  for (final lang in langs) {
    testWidgets('Unsent saves screen in "$lang": translated, retry + discard work, no errors', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400); // 360 × 800
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      final store = _Store()
        ..ops.addAll([
          {'id': 1, 'method': 'POST', 'endpoint': '/milk', 'payload': jsonEncode({'cowTag': 'C-101', 'date': '2026-11-27'}),
           'created_at': DateTime.now().millisecondsSinceEpoch - 3 * 3600 * 1000, 'retry_count': 2, 'status': 'pending', 'last_error': 'HTTP 503: Server error'},
          {'id': 2, 'method': 'PUT', 'endpoint': '/cows/abc', 'payload': jsonEncode({'tag_number': 'C-7'}),
           'created_at': DateTime.now().millisecondsSinceEpoch - 2 * 86400 * 1000, 'retry_count': 0, 'status': 'failed', 'last_error': 'HTTP 404: Cow not found'},
        ]);
      SyncService.store = store;
      SyncService.tokenProvider = () async => null; // no network in this test: "logged out" → nothing is sent
      SyncService.needsLogin.value = true;
      await SyncService.refreshCounts();

      final errors = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final msg = d.exceptionAsString();
        if (latin.contains(lang) || !msg.contains('overflowed')) errors.add(msg.split('\n').first);
      };
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(EasyLocalization(
            supportedLocales: langs.map((l) => Locale(l)).toList(),
            path: 'assets/translations',
            fallbackLocale: const Locale('en'),
            startLocale: Locale(lang),
            useOnlyLangCode: true,
            useFallbackTranslations: false, // a missing key must show up, not hide behind English
            child: Builder(builder: (context) => MaterialApp(
                  localizationsDelegates: context.localizationDelegates,
                  supportedLocales: context.supportedLocales,
                  locale: context.locale,
                  home: const PendingSyncScreen(),
                )),
          ));
          for (var i = 0; i < 30 && find.byType(PendingSyncScreen).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            await tester.pump();
          }
        });
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }

        final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').join('\n');
        expect(texts, isNot(contains('sync_')), reason: 'untranslated key on screen ($lang)');
        expect(find.text('C-101'), findsNothing); // tag is part of the description line…
        expect(texts, contains('C-101'), reason: 'op description shown');
        expect(texts, contains('HTTP 404: Cow not found'), reason: 'server reason shown');
        if (lang != 'en') {
          expect(texts, isNot(contains('Unsent saves')), reason: 'title still English in $lang');
        }

        // Retry on the failed one → becomes pending
        await tester.tap(find.byIcon(Icons.replay).last);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(store.ops.firstWhere((o) => o['id'] == 2)['status'], 'pending');

        // Discard the first → confirmation dialog → confirm
        await tester.tap(find.byIcon(Icons.delete_outline).first);
        await tester.pump(const Duration(milliseconds: 300));
        final dialogTexts = find.descendant(of: find.byType(AlertDialog), matching: find.byType(Text))
            .evaluate().map((e) => (e.widget as Text).data ?? '').join('\n');
        expect(dialogTexts, isNot(contains('sync_')));
        await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).last);
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(store.ops.map((o) => o['id']), [2]);

        expect(tester.takeException(), isNull);
        expect(errors, isEmpty, reason: '$lang: $errors');
      } finally {
        FlutterError.onError = old;
        SyncService.needsLogin.value = false;
      }
    });
  }
}
