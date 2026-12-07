import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';

import '../helpers.dart';

void main() {
  testWidgets('the card form previews text and character counts as you type', (
    WidgetTester tester,
  ) async {
    await pumpRecall(
      tester,
      library: LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
        ],
      ),
    );

    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a card'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card-preview')), findsOneWidget);
    expect(find.text('Front will appear here'), findsOneWidget);
    expect(find.text('Back will appear here'), findsOneWidget);
    expect(find.text('0 / 500 · 500 left'), findsNWidgets(2));

    await tester.enterText(find.byKey(const Key('card-front')), 'Stack');
    await tester.pump();

    expect(find.text('Front will appear here'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('card-preview-front'))).data,
      'Stack',
    );
    expect(find.text('5 / 500 · 495 left'), findsOneWidget);
    expect(find.text('Back will appear here'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('card-back')), 'LIFO');
    await tester.pump();

    expect(find.text('Back will appear here'), findsNothing);
    expect(
      tester.widget<Text>(find.byKey(const Key('card-preview-back'))).data,
      'LIFO',
    );
    expect(find.text('4 / 500 · 496 left'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('card-front')), '');
    await tester.pump();
    expect(find.text('Front will appear here'), findsOneWidget);
    expect(find.text('0 / 500 · 500 left'), findsOneWidget);
  });
}
