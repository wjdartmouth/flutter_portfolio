import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/data/library_repository.dart';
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

  LibrarySnapshot sample() {
    return LibrarySnapshot(
      decks: <Deck>[
        Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
      ],
      cards: <Flashcard>[
        card('c1', 'Stack', 'LIFO'),
        card('c2', 'Queue', 'FIFO'),
      ],
    );
  }

  Future<InMemoryLibraryRepository> openReview(WidgetTester tester) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      sample(),
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('rating a card can be undone in the same sitting', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = await openReview(tester);

    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();

    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('LIFO'), findsNothing);
    expect(find.text('2 of 2'), findsOneWidget);
    expect((await repository.load()).records, hasLength(1));

    await tester.tap(find.byTooltip('Undo last rating'));
    await tester.pumpAndSettle();

    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('LIFO'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.byKey(const Key('rating-good')), findsOneWidget);
    expect(find.text('Show answer'), findsNothing);
    final LibrarySnapshot library = await repository.load();
    expect(library.records, isEmpty);
    expect(library.card('c1')!.schedule.repetitions, 0);
    expect(library.card('c1')!.schedule, Schedule.fresh(testNow));
  });

  testWidgets('undo from the summary returns to the last card', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = await openReview(tester);

    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rating-easy')));
    await tester.pumpAndSettle();

    expect(find.text('Sitting complete'), findsOneWidget);
    expect(find.text('Undo last rating'), findsOneWidget);

    await tester.tap(find.text('Undo last rating'));
    await tester.pumpAndSettle();

    expect(find.text('Sitting complete'), findsNothing);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('FIFO'), findsOneWidget);
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('1 of 1'), findsNothing);
    expect(find.text('Show answer'), findsNothing);
    expect(find.byKey(const Key('rating-easy')), findsOneWidget);

    final LibrarySnapshot library = await repository.load();
    expect(library.records, hasLength(1));
    expect(library.records.single.cardId, 'c1');
    expect(library.card('c1')!.schedule.repetitions, 1);
    expect(library.card('c2')!.schedule.repetitions, 0);
  });

  testWidgets('leaving mid-review resumes the same card', (
    WidgetTester tester,
  ) async {
    await openReview(tester);

    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('show-answer')));
    await tester.pumpAndSettle();
    expect(find.text('LIFO'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Leave this review?'), findsOneWidget);
    expect(find.text('Ratings already given are saved.'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('LIFO'), findsNothing);

    await tester.tap(find.byKey(const Key('start-review')));
    await tester.pumpAndSettle();

    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('LIFO'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Show answer'), findsNothing);
    expect(find.byKey(const Key('rating-again')), findsOneWidget);
  });
}
