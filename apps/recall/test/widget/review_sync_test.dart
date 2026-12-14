import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/library/presentation/library_controller.dart';

import '../helpers.dart';

void main() {
  Flashcard card(String id, String front) {
    return Flashcard(
      id: id,
      deckId: 'deck_algo',
      front: front,
      back: 'Answer $front',
      createdAt: testNow.add(Duration(seconds: id.codeUnitAt(1))),
      schedule: Schedule.fresh(testNow),
    );
  }

  final LibrarySnapshot library = LibrarySnapshot(
    decks: <Deck>[
      Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
    ],
    cards: <Flashcard>[card('c1', 'Stack'), card('c2', 'Queue')],
  );

  testWidgets(
    'a card deleted while review is paused leaves the resumed sitting',
    (WidgetTester tester) async {
      final GoRouter router = await pumpRecall(tester, library: library);
      await tester.tap(find.text('Algorithms'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('start-review')));
      await tester.pumpAndSettle();
      expect(find.text('Stack'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();

      await tester.drag(find.text('Stack'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('Card deleted.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('start-review')));
      await tester.pumpAndSettle();

      expect(find.text('Card not found'), findsNothing);
      expect(find.text('Queue'), findsOneWidget);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(router.state.uri.path, '/decks/deck_algo/review');
    },
  );

  testWidgets('undoing a swipe on the paused deck puts the card back', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Stack'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgets(
    'deleting the current card from elsewhere moves to the next card',
    (WidgetTester tester) async {
      final GoRouter router = await pumpRecall(tester, library: library);
      router.go('/decks/deck_algo/review');
      await tester.pumpAndSettle();
      expect(find.text('Stack'), findsOneWidget);

      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.text('Stack')),
      );
      await container.read(libraryControllerProvider.notifier).deleteCard('c1');
      await tester.pumpAndSettle();

      expect(find.text('Card not found'), findsNothing);
      expect(find.text('Queue'), findsOneWidget);
    },
  );
}
