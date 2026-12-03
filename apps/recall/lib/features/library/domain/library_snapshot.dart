import 'package:flutter/foundation.dart';

import 'deck.dart';
import 'flashcard.dart';
import 'review_record.dart';

/// Everything Recall persists: decks, cards, and the ratings that feed stats.
@immutable
class LibrarySnapshot {
  const LibrarySnapshot({
    this.decks = const <Deck>[],
    this.cards = const <Flashcard>[],
    this.records = const <ReviewRecord>[],
  });

  final List<Deck> decks;
  final List<Flashcard> cards;
  final List<ReviewRecord> records;

  bool get isEmpty => decks.isEmpty;

  Deck? deck(String id) {
    for (final Deck item in decks) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  Flashcard? card(String id) {
    for (final Flashcard item in cards) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  /// Cards in [deckId], oldest first.
  List<Flashcard> cardsIn(String deckId) {
    final List<Flashcard> items = cards
        .where((Flashcard item) => item.deckId == deckId)
        .toList();
    items.sort((Flashcard a, Flashcard b) {
      final int created = a.createdAt.compareTo(b.createdAt);
      if (created != 0) {
        return created;
      }
      return a.id.compareTo(b.id);
    });
    return items;
  }

  int dueCount(String deckId, DateTime today) {
    var count = 0;
    for (final Flashcard item in cards) {
      if (item.deckId == deckId && item.schedule.isDueOn(today)) {
        count += 1;
      }
    }
    return count;
  }

  LibrarySnapshot copyWith({
    List<Deck>? decks,
    List<Flashcard>? cards,
    List<ReviewRecord>? records,
  }) {
    return LibrarySnapshot(
      decks: decks ?? this.decks,
      cards: cards ?? this.cards,
      records: records ?? this.records,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'decks': decks.map((Deck deck) => deck.toJson()).toList(),
      'cards': cards.map((Flashcard card) => card.toJson()).toList(),
      'records': records.map((ReviewRecord record) => record.toJson()).toList(),
    };
  }

  factory LibrarySnapshot.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawDecks =
        json['decks'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic> rawCards =
        json['cards'] as List<dynamic>? ?? const <dynamic>[];
    final List<dynamic> rawRecords =
        json['records'] as List<dynamic>? ?? const <dynamic>[];
    return LibrarySnapshot(
      decks: rawDecks
          .map((dynamic item) => Deck.fromJson(item as Map<String, dynamic>))
          .toList(),
      cards: rawCards
          .map(
            (dynamic item) => Flashcard.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      records: rawRecords
          .map(
            (dynamic item) =>
                ReviewRecord.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
