// Smoke tests for shared widgets (replaces Flutter's default counter template,
// which never matched this app and always failed).
import 'package:calviq/widgets/report_truncation_note.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)));

void main() {
  testWidgets('report truncation note: shows shown/total and opens the export', (tester) async {
    var exported = 0;
    await tester.pumpWidget(host(ReportTruncationNote(shown: 1000, total: 41999, onExport: () => exported++)));
    expect(find.text('Showing the first 1,000 of 41,999 records.'), findsOneWidget);
    await tester.tap(find.text('Export all'));
    expect(exported, 1);
  });

  testWidgets('report truncation note: works without a total (older servers)', (tester) async {
    await tester.pumpWidget(host(ReportTruncationNote(shown: 1000, total: null, onExport: () {})));
    expect(find.text('Showing the first 1,000 records.'), findsOneWidget);
  });

  testWidgets('report truncation note fits a phone screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(ReportTruncationNote(shown: 1000, total: 1234567, onExport: () {})));
    expect(tester.takeException(), isNull);
  });
}
