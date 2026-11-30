// Measures the report-screen change (A3): rows spread into one Column inside a
// sliver (old) vs a lazy SliverList (new), with the row count of a busy month
// on a large farm (42,000 vaccinations). Same row widget in both.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _row(int i) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [Text('Vac $i'), const Spacer(), Text('2026-11-${(i % 28) + 1}')]),
    );

void main() {
  const n = 42000;
  final rows = List.generate(n, (i) => i);
  int built = 0;

  testWidgets('old: every row built at once', (tester) async {
    built = 0;
    final sw = Stopwatch()..start();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Column(children: [...rows.map((i) { built++; return _row(i); })])),
    ]))));
    sw.stop();
    // ignore: avoid_print
    print('OLD  built $built rows, first frame ${sw.elapsedMilliseconds} ms');
    expect(built, n);
  });

  testWidgets('new: lazy SliverList builds only the visible rows', (tester) async {
    built = 0;
    final sw = Stopwatch()..start();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CustomScrollView(slivers: [
      SliverList.builder(itemCount: rows.length, itemBuilder: (_, i) { built++; return _row(rows[i]); }),
    ]))));
    sw.stop();
    // ignore: avoid_print
    print('NEW  built $built rows, first frame ${sw.elapsedMilliseconds} ms');
    expect(built, lessThan(60));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -20000));
    await tester.pump();
    expect(find.textContaining('Vac '), findsWidgets, reason: 'rows deep in the list still render on scroll');
  });
}
