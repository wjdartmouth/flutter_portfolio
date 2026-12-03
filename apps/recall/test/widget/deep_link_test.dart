import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/data/sample_library.dart';

import '../helpers.dart';

void main() {
  testWidgets('a deck deep link opens that deck', (WidgetTester tester) async {
    await pumpRecall(
      tester,
      library: buildSampleLibrary(now: testNow),
      initialLocation: '/decks/$sampleFlutterDeckId',
    );

    expect(find.text('Flutter foundations'), findsOneWidget);
    expect(find.text('When should you use a Key?'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
  });

  testWidgets('an unknown deck link explains that it is missing', (
    WidgetTester tester,
  ) async {
    await pumpRecall(
      tester,
      library: buildSampleLibrary(now: testNow),
      initialLocation: '/decks/missing',
    );

    expect(find.text('Deck not found'), findsOneWidget);
    expect(find.text('Back to decks'), findsOneWidget);
  });

  testWidgets('stats link into a deck', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpRecall(
      tester,
      library: buildSampleLibrary(now: testNow),
      initialLocation: '/stats',
    );

    expect(find.text('Due today'), findsWidgets);
    expect(find.byKey(const Key('due-today')), findsOneWidget);
    expect(find.text('11'), findsOneWidget);
    expect(find.text('No reviews yet'), findsOneWidget);

    await tester.tap(find.text('Office Japanese'));
    await tester.pumpAndSettle();
    expect(find.text('確認します'), findsOneWidget);
  });
}
