import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/review_record.dart';
import 'package:recall/features/library/domain/schedule.dart';

import '../helpers.dart';

void main() {
  Flashcard card(String id, String front, DateTime createdAt) {
    return Flashcard(
      id: id,
      deckId: 'deck_algo',
      front: front,
      back: 'Answer $front',
      createdAt: createdAt,
      schedule: Schedule.fresh(testNow),
    );
  }

  ReviewRecord record(String id, String cardId) {
    return ReviewRecord(
      id: id,
      deckId: 'deck_algo',
      cardId: cardId,
      rating: Rating.good,
      reviewedAt: testNow,
    );
  }

  testWidgets('canceling deck delete leaves the library unchanged', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
          Deck(
            id: 'deck_bio',
            name: 'Biology',
            createdAt: testNow.add(const Duration(seconds: 1)),
          ),
        ],
      ),
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete this deck?'), findsNothing);
    expect(find.text('Algorithms deleted.'), findsNothing);
    expect(find.text('Algorithms'), findsWidgets);
    expect((await repository.load()).decks, hasLength(2));
  });

  testWidgets('undo from the deck snackbar restores the deck and its cards', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
          Deck(
            id: 'deck_bio',
            name: 'Biology',
            createdAt: testNow.add(const Duration(seconds: 1)),
          ),
        ],
        cards: <Flashcard>[
          card('c1', 'Stack', testNow),
          Flashcard(
            id: 'bio',
            deckId: 'deck_bio',
            front: 'Cell',
            back: 'Unit of life',
            createdAt: testNow,
            schedule: Schedule.fresh(testNow),
          ),
        ],
        records: <ReviewRecord>[record('r1', 'c1')],
      ),
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('No decks yet'), findsNothing);
    expect(find.text('Algorithms'), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Algorithms deleted.'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(
      (await repository.load()).decks.map((Deck deck) => deck.id),
      <String>['deck_bio'],
    );

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Algorithms'), findsOneWidget);
    expect(find.text('Biology'), findsOneWidget);
    final LibrarySnapshot library = await repository.load();
    expect(library.decks.map((Deck deck) => deck.id), <String>[
      'deck_algo',
      'deck_bio',
    ]);
    expect(library.cards.map((Flashcard item) => item.id), <String>[
      'c1',
      'bio',
    ]);
    expect(library.records.single.cardId, 'c1');

    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    expect(find.text('Stack'), findsOneWidget);
  });

  testWidgets('undo from the card snackbar restores the card and its records', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
        ],
        cards: <Flashcard>[
          card('c1', 'Stack', testNow),
          card('c2', 'Queue', testNow.add(const Duration(seconds: 1))),
        ],
        records: <ReviewRecord>[record('r1', 'c1'), record('r2', 'c2')],
      ),
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stack'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete card'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this card?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Card deleted.'), findsNothing);
    expect(find.text('Edit card'), findsOneWidget);
    expect((await repository.load()).cards, hasLength(2));

    await tester.tap(find.text('Delete card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Stack'), findsNothing);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('Card deleted.'), findsOneWidget);
    expect((await repository.load()).cards.map((Flashcard item) => item.id), [
      'c2',
    ]);
    expect((await repository.load()).records.single.id, 'r2');

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);
    final LibrarySnapshot library = await repository.load();
    expect(library.cards.map((Flashcard item) => item.id), <String>[
      'c1',
      'c2',
    ]);
    expect(library.records.map((ReviewRecord item) => item.id), <String>[
      'r1',
      'r2',
    ]);
  });

  testWidgets('swiping a card deletes it and undo restores its place', (
    WidgetTester tester,
  ) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
        ],
        cards: <Flashcard>[
          card('c1', 'Stack', testNow),
          card('c2', 'Queue', testNow.add(const Duration(seconds: 1))),
          card('c3', 'Heap', testNow.add(const Duration(seconds: 2))),
        ],
        records: <ReviewRecord>[record('r2', 'c2')],
      ),
    );
    await pumpRecall(tester, repository: repository);
    await tester.tap(find.text('Algorithms'));
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Stack')).dy,
      lessThan(tester.getTopLeft(find.text('Queue')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Queue')).dy,
      lessThan(tester.getTopLeft(find.text('Heap')).dy),
    );

    await tester.drag(find.text('Queue'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Queue'), findsNothing);
    expect(find.text('Stack'), findsOneWidget);
    expect(find.text('Heap'), findsOneWidget);
    expect(find.text('Card deleted.'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('Delete this card?'), findsNothing);
    LibrarySnapshot library = await repository.load();
    expect(library.cards.map((Flashcard item) => item.id), <String>[
      'c1',
      'c3',
    ]);
    expect(library.records, isEmpty);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Queue'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Stack')).dy,
      lessThan(tester.getTopLeft(find.text('Queue')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Queue')).dy,
      lessThan(tester.getTopLeft(find.text('Heap')).dy),
    );
    library = await repository.load();
    expect(library.cards.map((Flashcard item) => item.id), <String>[
      'c1',
      'c2',
      'c3',
    ]);
    expect(library.records.single.id, 'r2');
  });
}
