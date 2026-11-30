// Widget tests for ParentCowPickerField (dam picker on Add/Edit Cow and Calf).
import 'package:calviq/widgets/parent_cow_picker_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)));

void main() {
  testWidgets('edit mode: shows the selected mother\'s tag (resolved once)', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(ParentCowPickerField(
      selectedId: 'cow-1',
      onChanged: (_) {},
      loadTag: (id) async { calls++; return id == 'cow-1' ? 'P000123' : null; },
    )));
    await tester.pumpAndSettle();
    expect(find.text('P000123'), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('clear button reports "no mother" (null)', (tester) async {
    String? value = 'cow-1';
    await tester.pumpWidget(host(StatefulBuilder(builder: (context, setState) => ParentCowPickerField(
      selectedId: value,
      onChanged: (v) => setState(() => value = v),
      loadTag: (_) async => 'P000123',
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(value, isNull);
    expect(find.text('P000123'), findsNothing);
    expect(find.byIcon(Icons.search), findsOneWidget);
  });

  testWidgets('no selection: no lookup, search icon shown', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(ParentCowPickerField(
      selectedId: null,
      onChanged: (_) {},
      loadTag: (_) async { calls++; return null; },
    )));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.byIcon(Icons.search), findsOneWidget);
  });
}
