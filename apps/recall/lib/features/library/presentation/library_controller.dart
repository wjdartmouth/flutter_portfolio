import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/id_generator.dart';
import '../../../app/providers.dart';
import '../data/library_repository.dart';
import '../domain/deck.dart';
import '../domain/flashcard.dart';
import '../domain/library_snapshot.dart';
import '../domain/review_record.dart';
import '../domain/schedule.dart';
import '../domain/validation.dart';

final libraryControllerProvider =
    AsyncNotifierProvider<LibraryController, LibrarySnapshot>(
      LibraryController.new,
    );

class LibraryController extends AsyncNotifier<LibrarySnapshot> {
  LibraryRepository get _repository => ref.read(libraryRepositoryProvider);

  DateTime get _now => ref.read(clockProvider)();

  IdGenerator get _ids => ref.read(idGeneratorProvider);

  @override
  Future<LibrarySnapshot> build() => _repository.load(now: _now);

  Future<LibrarySnapshot> _current() async {
    return state.asData?.value ?? await future;
  }

  Future<void> _commit(LibrarySnapshot next) async {
    final LibrarySnapshot? previous = state.asData?.value;
    state = AsyncData<LibrarySnapshot>(next);
    try {
      await _repository.save(next);
    } catch (error, stackTrace) {
      if (previous != null) {
        state = AsyncData<LibrarySnapshot>(previous);
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<Deck> createDeck({
    required String name,
    String description = '',
  }) async {
    _reject(DeckName.validate(name));
    _reject(DeckDescription.validate(description));
    final LibrarySnapshot current = await _current();
    final Deck deck = Deck(
      id: _ids.next('deck'),
      name: name.trim(),
      description: description.trim(),
      createdAt: _now,
    );
    await _commit(
      current.copyWith(decks: <Deck>[...current.decks, deck]),
    );
    return deck;
  }

  Future<void> updateDeck(Deck deck) async {
    _reject(DeckName.validate(deck.name));
    _reject(DeckDescription.validate(deck.description));
    final LibrarySnapshot current = await _current();
    await _commit(
      current.copyWith(
        decks: <Deck>[
          for (final Deck item in current.decks)
            if (item.id == deck.id) deck else item,
        ],
      ),
    );
  }

  Future<void> deleteDeck(String id) async {
    final LibrarySnapshot current = await _current();
    await _commit(
      current.copyWith(
        decks: current.decks.where((Deck deck) => deck.id != id).toList(),
        cards: current.cards
            .where((Flashcard card) => card.deckId != id)
            .toList(),
        records: current.records
            .where((ReviewRecord record) => record.deckId != id)
            .toList(),
      ),
    );
  }

  Future<Flashcard> createCard({
    required String deckId,
    required String front,
    required String back,
  }) async {
    _reject(CardText.validateFront(front));
    _reject(CardText.validateBack(back));
    final LibrarySnapshot current = await _current();
    if (current.deck(deckId) == null) {
      throw ArgumentError('Deck not found.');
    }
    final DateTime now = _now;
    final Flashcard card = Flashcard(
      id: _ids.next('card'),
      deckId: deckId,
      front: front.trim(),
      back: back.trim(),
      createdAt: now,
      schedule: Schedule.fresh(now),
    );
    await _commit(
      current.copyWith(cards: <Flashcard>[...current.cards, card]),
    );
    return card;
  }

  Future<void> updateCard(Flashcard card) async {
    _reject(CardText.validateFront(card.front));
    _reject(CardText.validateBack(card.back));
    final LibrarySnapshot current = await _current();
    await _commit(
      current.copyWith(
        cards: <Flashcard>[
          for (final Flashcard item in current.cards)
            if (item.id == card.id) card else item,
        ],
      ),
    );
  }

  Future<void> deleteCard(String id) async {
    final LibrarySnapshot current = await _current();
    await _commit(
      current.copyWith(
        cards: current.cards.where((Flashcard card) => card.id != id).toList(),
        records: current.records
            .where((ReviewRecord record) => record.cardId != id)
            .toList(),
      ),
    );
  }

  Future<void> applyReview({
    required Flashcard card,
    required ReviewRecord record,
  }) async {
    final LibrarySnapshot current = await _current();
    await _commit(
      current.copyWith(
        cards: <Flashcard>[
          for (final Flashcard item in current.cards)
            if (item.id == card.id) card else item,
        ],
        records: <ReviewRecord>[...current.records, record],
      ),
    );
  }

  void _reject(String? error) {
    if (error != null) {
      throw ArgumentError(error);
    }
  }
}
