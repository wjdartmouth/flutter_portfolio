import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recall/app/providers.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/review_record.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/library/presentation/library_controller.dart';

void main() {
  final DateTime now = DateTime(2026, 12, 7, 9);

  Deck deck(String id, {String? name}) {
    return Deck(id: id, name: name ?? id, createdAt: now);
  }

  Flashcard card(String id, String deckId, {Schedule? schedule}) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: 'Front $id',
      back: 'Back $id',
      createdAt: now,
      schedule: schedule ?? Schedule.fresh(now),
    );
  }

  ReviewRecord record(String id, String deckId, String cardId) {
    return ReviewRecord(
      id: id,
      deckId: deckId,
      cardId: cardId,
      rating: Rating.good,
      reviewedAt: now,
    );
  }

  Future<
    ({
      ProviderContainer container,
      InMemoryLibraryRepository repository,
      LibraryController controller,
    })
  >
  boot(LibrarySnapshot snapshot) async {
    final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
      snapshot,
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        libraryRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    await container.read(libraryControllerProvider.future);
    return (
      container: container,
      repository: repository,
      controller: container.read(libraryControllerProvider.notifier),
    );
  }

  LibrarySnapshot saved(ProviderContainer container) {
    return container.read(libraryControllerProvider).requireValue;
  }

  test('revertReview restores the schedule and drops that record', () async {
    final Schedule fresh = Schedule.fresh(now);
    final Schedule passed = fresh.copyWith(
      repetitions: 1,
      intervalDays: 1,
      due: DateTime(2026, 12, 8),
    );
    final result = await boot(
      LibrarySnapshot(
        decks: <Deck>[deck('deck')],
        cards: <Flashcard>[card('c1', 'deck')],
        records: <ReviewRecord>[record('older', 'deck', 'c1')],
      ),
    );

    await result.controller.applyReview(
      card: card('c1', 'deck', schedule: passed),
      record: record('latest', 'deck', 'c1'),
    );
    expect(saved(result.container).card('c1')!.schedule.repetitions, 1);
    expect(saved(result.container).records, hasLength(2));

    await result.controller.revertReview(
      cardId: 'c1',
      schedule: fresh,
      recordId: 'latest',
    );

    final LibrarySnapshot library = saved(result.container);
    expect(library.card('c1')!.schedule, fresh);
    expect(library.records.map((ReviewRecord item) => item.id), <String>[
      'older',
    ]);
    final LibrarySnapshot persisted = await result.repository.load();
    expect(persisted.card('c1')!.schedule, fresh);
    expect(persisted.records, hasLength(1));
  });

  test(
    'restoreDeck puts the deck, cards, and records back at their indexes',
    () async {
      final LibrarySnapshot original = LibrarySnapshot(
        decks: <Deck>[
          deck('a', name: 'Algorithms'),
          deck('b', name: 'Biology'),
          deck('c', name: 'Chemistry'),
        ],
        cards: <Flashcard>[
          card('a1', 'a'),
          card('b1', 'b'),
          card('a2', 'a'),
          card('c1', 'c'),
        ],
        records: <ReviewRecord>[
          record('r-b', 'b', 'b1'),
          record('r-a1', 'a', 'a1'),
          record('r-c', 'c', 'c1'),
          record('r-a2', 'a', 'a2'),
        ],
      );
      final result = await boot(original);

      final DeckDeletion? deletion = await result.controller.deleteDeck('a');
      expect(deletion, isNotNull);
      expect(
        saved(result.container).decks.map((Deck item) => item.id),
        <String>['b', 'c'],
      );
      expect(
        saved(result.container).cards.map((Flashcard item) => item.id),
        <String>['b1', 'c1'],
      );
      expect(
        saved(result.container).records.map((ReviewRecord item) => item.id),
        <String>['r-b', 'r-c'],
      );

      await result.controller.restoreDeck(deletion!);

      final LibrarySnapshot library = saved(result.container);
      expect(library.decks.map((Deck item) => item.id), <String>[
        'a',
        'b',
        'c',
      ]);
      expect(library.decks[0].name, 'Algorithms');
      expect(library.cards.map((Flashcard item) => item.id), <String>[
        'a1',
        'b1',
        'a2',
        'c1',
      ]);
      expect(library.records.map((ReviewRecord item) => item.id), <String>[
        'r-b',
        'r-a1',
        'r-c',
        'r-a2',
      ]);
      final LibrarySnapshot persisted = await result.repository.load();
      expect(persisted.cards.map((Flashcard item) => item.id), <String>[
        'a1',
        'b1',
        'a2',
        'c1',
      ]);
    },
  );

  test(
    'restoreCard puts the card and its records back at their indexes',
    () async {
      final LibrarySnapshot original = LibrarySnapshot(
        decks: <Deck>[deck('deck')],
        cards: <Flashcard>[
          card('c0', 'deck'),
          card('c1', 'deck'),
          card('c2', 'deck'),
        ],
        records: <ReviewRecord>[
          record('r0', 'deck', 'c0'),
          record('r1a', 'deck', 'c1'),
          record('r2', 'deck', 'c2'),
          record('r1b', 'deck', 'c1'),
        ],
      );
      final result = await boot(original);

      final CardDeletion? deletion = await result.controller.deleteCard('c1');
      expect(deletion?.index, 1);
      expect(
        saved(result.container).cards.map((Flashcard item) => item.id),
        <String>['c0', 'c2'],
      );
      expect(
        saved(result.container).records.map((ReviewRecord item) => item.id),
        <String>['r0', 'r2'],
      );

      await result.controller.restoreCard(deletion!);

      final LibrarySnapshot library = saved(result.container);
      expect(library.cards.map((Flashcard item) => item.id), <String>[
        'c0',
        'c1',
        'c2',
      ]);
      expect(library.card('c1')!.front, 'Front c1');
      expect(library.records.map((ReviewRecord item) => item.id), <String>[
        'r0',
        'r1a',
        'r2',
        'r1b',
      ]);
      final LibrarySnapshot persisted = await result.repository.load();
      expect(persisted.records, hasLength(4));
      expect(persisted.cards[1].id, 'c1');
    },
  );

  test(
    'deleting a missing deck or card leaves the library unchanged',
    () async {
      final result = await boot(
        LibrarySnapshot(
          decks: <Deck>[deck('deck')],
          cards: <Flashcard>[card('c1', 'deck')],
        ),
      );

      expect(await result.controller.deleteDeck('missing'), isNull);
      expect(await result.controller.deleteCard('missing'), isNull);
      expect(saved(result.container).decks, hasLength(1));
      expect(saved(result.container).cards, hasLength(1));
    },
  );
}
