import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/schedule.dart';

import '../helpers.dart';

void main() {
  Flashcard card(String id, String front, String back) {
    return Flashcard(
      id: id,
      deckId: 'deck_algo',
      front: front,
      back: back,
      createdAt: testNow,
      schedule: Schedule.fresh(testNow),
    );
  }

  testWidgets('a review rates cards and opens the session summary', (
    WidgetTester tester,
  ) async {
    await pumpRecall(
      tester,
      library: LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
        ],
        cards: <Flashcard>[
          card('c1', 'Stack', 'LIFO'),
          card('c2', 'Queue', 'FIFO'),
        ],
      ),
    );

    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    expect(find.text('2 cards · 2 cards due'), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();

    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('LIFO'), findsNothing);
    expect(find.text('1 of 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    expect(find.text('LIFO'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('FIFO'), findsNothing);
    expect(find.text('Stack'), findsNothing);

    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    expect(find.text('FIFO'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rating-easy')));
    await tester.pumpAndSettle();

    expect(find.text('Sitting complete'), findsOneWidget);
    expect(find.text('2 ratings across 2 cards.'), findsOneWidget);
    expect(find.text('Next review due tomorrow.'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);

    await tester.tap(find.byKey(const Key('back-to-deck')));
    await tester.pumpAndSettle();
    expect(find.text('2 cards · Nothing due'), findsOneWidget);
  });
}
