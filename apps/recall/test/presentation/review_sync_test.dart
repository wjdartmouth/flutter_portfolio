import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/library/presentation/library_controller.dart';
import 'package:recall/features/review/domain/review_session.dart';
import 'package:recall/features/review/presentation/review_session_controller.dart';

import '../helpers.dart';

void main() {
  Flashcard card(String id, {String deckId = 'deck_algo', DateTime? due}) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: 'Front $id',
      back: 'Back $id',
      createdAt: testNow,
      schedule: Schedule.fresh(due ?? testNow),
    );
  }

  Future<ProviderContainer> containerWith(LibrarySnapshot library) async {
    final ProviderContainer container = ProviderContainer(
      overrides: testOverrides(repository: InMemoryLibraryRepository(library)),
    );
    addTearDown(container.dispose);
    // Keep the sitting alive between reads, as the review screen does.
    container.listen(reviewSessionProvider, (_, _) {});
    await container.read(libraryControllerProvider.future);
    return container;
  }

  final LibrarySnapshot three = LibrarySnapshot(
    decks: <Deck>[
      Deck(id: 'deck_algo', name: 'Algorithms', createdAt: testNow),
    ],
    cards: <Flashcard>[card('a'), card('b'), card('c')],
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test(
    'deleting a card while the sitting waits removes it from the queue',
    () async {
      final ProviderContainer container = await containerWith(three);
      final ReviewSessionController review = container.read(
        reviewSessionProvider.notifier,
      );
      review.ensureStarted('deck_algo');
      expect(container.read(reviewSessionProvider)!.queue, <String>[
        'a',
        'b',
        'c',
      ]);

      await container.read(libraryControllerProvider.notifier).deleteCard('a');
      await settle();

      expect(container.read(reviewSessionProvider)!.queue, <String>['b', 'c']);
    },
  );

  test(
    'undoing that delete puts the card back at the end of the queue',
    () async {
      final ProviderContainer container = await containerWith(three);
      final LibraryController library = container.read(
        libraryControllerProvider.notifier,
      );
      container.read(reviewSessionProvider.notifier).ensureStarted('deck_algo');

      final CardDeletion deletion = (await library.deleteCard('b'))!;
      await settle();
      expect(container.read(reviewSessionProvider)!.queue, <String>['a', 'c']);

      await library.restoreCard(deletion);
      await settle();
      expect(container.read(reviewSessionProvider)!.queue, <String>[
        'a',
        'c',
        'b',
      ]);
    },
  );

  test('a card added to the deck joins the sitting when it is due', () async {
    final ProviderContainer container = await containerWith(three);
    final LibraryController library = container.read(
      libraryControllerProvider.notifier,
    );
    container.read(reviewSessionProvider.notifier).ensureStarted('deck_algo');

    await library.createCard(deckId: 'deck_algo', front: 'New', back: 'Card');
    await settle();

    final ReviewSession session = container.read(reviewSessionProvider)!;
    expect(session.queue, hasLength(4));
    expect(session.queue.take(3), <String>['a', 'b', 'c']);
  });

  test('a card added to another deck does not join', () async {
    final ProviderContainer container = await containerWith(
      three.copyWith(
        decks: <Deck>[
          ...three.decks,
          Deck(id: 'deck_bio', name: 'Biology', createdAt: testNow),
        ],
      ),
    );
    container.read(reviewSessionProvider.notifier).ensureStarted('deck_algo');
    await container
        .read(libraryControllerProvider.notifier)
        .createCard(deckId: 'deck_bio', front: 'Cell', back: 'Unit');
    await settle();
    expect(container.read(reviewSessionProvider)!.queue, <String>[
      'a',
      'b',
      'c',
    ]);
  });

  test(
    'deleting the deck keeps the sitting, and undo brings it back',
    () async {
      final ProviderContainer container = await containerWith(three);
      final LibraryController library = container.read(
        libraryControllerProvider.notifier,
      );
      final ReviewSessionController review = container.read(
        reviewSessionProvider.notifier,
      );
      review.ensureStarted('deck_algo');
      review.reveal();
      await review.rate(Rating.good);

      final DeckDeletion deletion = (await library.deleteDeck('deck_algo'))!;
      await settle();
      expect(container.read(reviewSessionProvider)!.queue, <String>['b', 'c']);

      await library.restoreDeck(deletion);
      await settle();
      review.ensureStarted('deck_algo');
      final ReviewSession resumed = container.read(reviewSessionProvider)!;
      expect(resumed.queue, <String>['b', 'c']);
      expect(resumed.outcomes, hasLength(1));
    },
  );

  test('resuming after a card was deleted while away drops it', () async {
    final ProviderContainer container = await containerWith(three);
    final ReviewSessionController review = container.read(
      reviewSessionProvider.notifier,
    );
    review.ensureStarted('deck_algo');
    await container.read(libraryControllerProvider.notifier).deleteCard('a');
    await settle();
    review.ensureStarted('deck_algo');
    expect(container.read(reviewSessionProvider)!.currentCardId, 'b');
  });
}
