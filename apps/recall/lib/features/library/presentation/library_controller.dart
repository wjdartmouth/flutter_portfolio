import 'package:flutter/foundation.dart';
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

/// A deck removed by [LibraryController.deleteDeck], with the list positions
/// needed to put it, its cards, and its review records back.
@immutable
class DeckDeletion {
  const DeckDeletion({
    required this.deck,
    required this.index,
    required this.cards,
    required this.cardIndexes,
    required this.records,
    required this.recordIndexes,
  });

  final Deck deck;
  final int index;
  final List<Flashcard> cards;
  final List<int> cardIndexes;
  final List<ReviewRecord> records;
  final List<int> recordIndexes;
}

/// A card removed by [LibraryController.deleteCard], with its records.
@immutable
class CardDeletion {
  const CardDeletion({
    required this.card,
    required this.index,
    required this.records,
    required this.recordIndexes,
  });

  final Flashcard card;
  final int index;
  final List<ReviewRecord> records;
  final List<int> recordIndexes;
}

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
    await _commit(current.copyWith(decks: <Deck>[...current.decks, deck]));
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

  /// Removes [id] and returns enough to restore it. Null when it is already gone.
  Future<DeckDeletion?> deleteDeck(String id) async {
    final LibrarySnapshot current = await _current();
    final int index = current.decks.indexWhere((Deck deck) => deck.id == id);
    if (index < 0) {
      return null;
    }
    final List<Flashcard> cards = <Flashcard>[];
    final List<int> cardIndexes = <int>[];
    for (var i = 0; i < current.cards.length; i++) {
      if (current.cards[i].deckId == id) {
        cards.add(current.cards[i]);
        cardIndexes.add(i);
      }
    }
    final List<ReviewRecord> records = <ReviewRecord>[];
    final List<int> recordIndexes = <int>[];
    for (var i = 0; i < current.records.length; i++) {
      if (current.records[i].deckId == id) {
        records.add(current.records[i]);
        recordIndexes.add(i);
      }
    }
    final DeckDeletion deletion = DeckDeletion(
      deck: current.decks[index],
      index: index,
      cards: cards,
      cardIndexes: cardIndexes,
      records: records,
      recordIndexes: recordIndexes,
    );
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
    return deletion;
  }

  /// Puts a deleted deck back at [DeckDeletion.index], with its cards and records.
  Future<void> restoreDeck(DeckDeletion deletion) async {
    final LibrarySnapshot current = await _current();
    final List<Deck> decks = <Deck>[
      for (final Deck deck in current.decks)
        if (deck.id != deletion.deck.id) deck,
    ];
    _insertAt(decks, deletion.index, deletion.deck);
    final Set<String> cardIds = <String>{
      for (final Flashcard card in deletion.cards) card.id,
    };
    final List<Flashcard> cards = <Flashcard>[
      for (final Flashcard card in current.cards)
        if (!cardIds.contains(card.id)) card,
    ];
    _insertIndexed(cards, deletion.cardIndexes, deletion.cards);
    final Set<String> recordIds = <String>{
      for (final ReviewRecord record in deletion.records) record.id,
    };
    final List<ReviewRecord> records = <ReviewRecord>[
      for (final ReviewRecord record in current.records)
        if (!recordIds.contains(record.id)) record,
    ];
    _insertIndexed(records, deletion.recordIndexes, deletion.records);
    await _commit(
      current.copyWith(decks: decks, cards: cards, records: records),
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
    await _commit(current.copyWith(cards: <Flashcard>[...current.cards, card]));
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

  /// Removes [id] and returns enough to restore it. Null when it is already gone.
  Future<CardDeletion?> deleteCard(String id) async {
    final LibrarySnapshot current = await _current();
    final int index = current.cards.indexWhere(
      (Flashcard card) => card.id == id,
    );
    if (index < 0) {
      return null;
    }
    final List<ReviewRecord> records = <ReviewRecord>[];
    final List<int> recordIndexes = <int>[];
    for (var i = 0; i < current.records.length; i++) {
      if (current.records[i].cardId == id) {
        records.add(current.records[i]);
        recordIndexes.add(i);
      }
    }
    final CardDeletion deletion = CardDeletion(
      card: current.cards[index],
      index: index,
      records: records,
      recordIndexes: recordIndexes,
    );
    await _commit(
      current.copyWith(
        cards: current.cards.where((Flashcard card) => card.id != id).toList(),
        records: current.records
            .where((ReviewRecord record) => record.cardId != id)
            .toList(),
      ),
    );
    return deletion;
  }

  /// Puts a deleted card back at [CardDeletion.index], with its review records.
  Future<void> restoreCard(CardDeletion deletion) async {
    final LibrarySnapshot current = await _current();
    final List<Flashcard> cards = <Flashcard>[
      for (final Flashcard card in current.cards)
        if (card.id != deletion.card.id) card,
    ];
    _insertAt(cards, deletion.index, deletion.card);
    final Set<String> recordIds = <String>{
      for (final ReviewRecord record in deletion.records) record.id,
    };
    final List<ReviewRecord> records = <ReviewRecord>[
      for (final ReviewRecord record in current.records)
        if (!recordIds.contains(record.id)) record,
    ];
    _insertIndexed(records, deletion.recordIndexes, deletion.records);
    await _commit(current.copyWith(cards: cards, records: records));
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

  /// Restores [cardId] to [schedule] and drops the review record [recordId].
  Future<void> revertReview({
    required String cardId,
    required Schedule schedule,
    required String recordId,
  }) async {
    final LibrarySnapshot current = await _current();
    final Flashcard? card = current.card(cardId);
    if (card == null) {
      return;
    }
    await _commit(
      current.copyWith(
        cards: <Flashcard>[
          for (final Flashcard item in current.cards)
            if (item.id == cardId) item.copyWith(schedule: schedule) else item,
        ],
        records: <ReviewRecord>[
          for (final ReviewRecord record in current.records)
            if (record.id != recordId) record,
        ],
      ),
    );
  }

  void _reject(String? error) {
    if (error != null) {
      throw ArgumentError(error);
    }
  }
}

void _insertAt<T>(List<T> items, int index, T value) {
  final int at = index.clamp(0, items.length);
  items.insert(at, value);
}

/// Inserts [values] at their original [indexes], lowest index first.
///
/// On the list left after those items were removed, each original index is
/// the right slot once every earlier item is already back.
void _insertIndexed<T>(List<T> items, List<int> indexes, List<T> values) {
  final List<int> order = List<int>.generate(values.length, (int i) => i)
    ..sort((int a, int b) => indexes[a].compareTo(indexes[b]));
  for (final int i in order) {
    _insertAt(items, indexes[i], values[i]);
  }
}
