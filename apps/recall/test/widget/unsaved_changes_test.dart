import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/schedule.dart';

import '../helpers.dart';

void main() {
  final LibrarySnapshot library = LibrarySnapshot(
    decks: <Deck>[
      Deck(
        id: 'deck_algo',
        name: 'Algorithms',
        description: 'Sorting',
        createdAt: testNow,
      ),
    ],
    cards: <Flashcard>[
      Flashcard(
        id: 'c1',
        deckId: 'deck_algo',
        front: 'Stack',
        back: 'LIFO',
        createdAt: testNow,
        schedule: Schedule.fresh(testNow),
      ),
    ],
  );

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('a clean deck form leaves without asking', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Add a deck'));
    await tester.pumpAndSettle();
    expect(find.text('New deck'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('New deck'), findsNothing);
  });

  testWidgets('an edited deck form asks, and Keep editing stays on the form', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit deck'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('deck-name')), 'Algorithms 2');
    await tester.pump();

    await systemBack(tester);
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('keep-editing')));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit deck'), findsOneWidget);
    expect(find.text('Algorithms 2'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('discard-changes')));
    await tester.pumpAndSettle();
    expect(find.text('Edit deck'), findsNothing);
    expect(find.text('Algorithms'), findsOneWidget);
  });

  testWidgets('typing and then restoring the original text leaves freely', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit deck'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('deck-description')),
      'Changed',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('deck-description')),
      'Sorting',
    );
    await tester.pump();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit deck'), findsNothing);
  });

  testWidgets('saving an edited deck leaves without asking', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      library,
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit deck'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('deck-name')), 'Algorithms 2');
    await tester.pump();
    await tester.tap(find.byKey(const Key('save-deck')));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit deck'), findsNothing);
    expect(find.text('Algorithms 2'), findsOneWidget);
  });

  testWidgets('creating a deck opens it without asking', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Add a deck'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('deck-name')), 'Biology');
    await tester.pump();
    await tester.tap(find.byKey(const Key('save-deck')));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('New deck'), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Add a card'), findsOneWidget);
  });

  testWidgets('a failed save keeps the typed text and still guards leaving', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Add a deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-deck')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a deck name.'), findsOneWidget);
    final EditableText name = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('deck-name')),
        matching: find.byType(EditableText),
      ),
    );
    expect(name.focusNode.hasFocus, isTrue);

    await tester.enterText(find.byKey(const Key('deck-name')), 'Draft');
    await tester.pump();
    await systemBack(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('an edited card form asks before leaving', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await pumpRecall(tester, library: library);
    router.go('/decks/deck_algo/cards/c1');
    await tester.pumpAndSettle();
    expect(find.text('Edit card'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('card-back')),
      'Last in, first out',
    );
    await tester.pump();
    await systemBack(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('discard-changes')));
    await tester.pumpAndSettle();
    expect(find.text('Edit card'), findsNothing);
    expect(find.text('Stack'), findsOneWidget);
  });

  testWidgets('saving a card leaves without asking', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a card'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-front')), 'Queue');
    await tester.enterText(find.byKey(const Key('card-back')), 'FIFO');
    await tester.pump();
    await tester.tap(find.byKey(const Key('save-card')));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('New card'), findsNothing);
    expect(find.text('Queue'), findsOneWidget);
  });

  testWidgets('deleting a card from its edited form leaves without asking', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stack'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('card-front')), 'Stack edited');
    await tester.pump();

    await tester.tap(find.text('Delete card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Edit card'), findsNothing);
    expect(find.text('Card deleted.'), findsOneWidget);
  });
}
