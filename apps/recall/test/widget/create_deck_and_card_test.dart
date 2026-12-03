import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';

import '../helpers.dart';

void main() {
  testWidgets('creating a deck and a card shows field errors, then clears them', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester);

    await tester.tap(find.text('Add a deck'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-deck')));
    await tester.pump();
    expect(find.text('Enter a deck name.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('deck-name')), 'Algorithms');
    await tester.pump();
    expect(find.text('Enter a deck name.'), findsNothing);

    await tester.tap(find.byKey(const Key('save-deck')));
    await tester.pumpAndSettle();
    expect(find.text('Algorithms'), findsOneWidget);
    expect(find.text('No cards yet. Add a prompt and an answer to start reviewing.'), findsOneWidget);

    await tester.tap(find.text('Add a card'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-card')));
    await tester.pump();
    expect(find.text('Enter the front of the card.'), findsOneWidget);
    expect(find.text('Enter the back of the card.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('card-front')), 'What is a stack?');
    await tester.pump();
    expect(find.text('Enter the front of the card.'), findsNothing);
    expect(find.text('Enter the back of the card.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('card-back')), 'A LIFO collection.');
    await tester.pump();
    expect(find.text('Enter the back of the card.'), findsNothing);

    await tester.tap(find.byKey(const Key('save-card')));
    await tester.pumpAndSettle();
    expect(find.text('What is a stack?'), findsOneWidget);
    expect(find.text('New · Due today'), findsOneWidget);
  });

  testWidgets('deleting a deck returns to the empty list', (
    WidgetTester tester,
  ) async {
    await pumpRecall(
      tester,
      library: LibrarySnapshot(
        decks: <Deck>[
          Deck(
            id: 'deck_algo',
            name: 'Algorithms',
            createdAt: testNow,
          ),
        ],
      ),
    );

    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No decks yet'), findsOneWidget);
    expect(find.text('Algorithms'), findsNothing);
  });
}
