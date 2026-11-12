import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/shared/widgets/today_ring.dart';

void main() {
  testWidgets('announces completion progress', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: TodayRing(completed: 2, total: 5))),
      ),
    );

    expect(find.text('2'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TodayRing)),
      matchesSemantics(label: '2 of 5 complete today', value: '40 percent'),
    );
  });

  testWidgets('animates the ring then settles on the completed count', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: TodayRing(completed: 3, total: 4))),
      ),
    );

    expect(find.text('3'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('skips animation when Reduce Motion is on', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          );
        },
        home: const Scaffold(
          body: Center(
            child: TodayRing(completed: 4, total: 4, celebrate: true),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.text('4'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
