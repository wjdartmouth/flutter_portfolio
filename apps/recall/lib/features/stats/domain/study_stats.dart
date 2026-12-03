import '../../../shared/utils/calendar_date.dart';
import '../../library/domain/deck.dart';
import '../../library/domain/flashcard.dart';
import '../../library/domain/library_snapshot.dart';

/// Counts derived from a [LibrarySnapshot]. No widget should add these up.
class StudyStats {
  const StudyStats({
    required this.deckCount,
    required this.cardCount,
    required this.dueToday,
    required this.newCount,
    required this.reviewsToday,
    required this.reviewsThisWeek,
    required this.successCount,
    required this.reviewCount,
    required this.decks,
  });

  final int deckCount;
  final int cardCount;
  final int dueToday;
  final int newCount;
  final int reviewsToday;

  /// Monday through Sunday of the week that contains today.
  final int reviewsThisWeek;

  /// Ratings other than Again.
  final int successCount;
  final int reviewCount;
  final List<DeckStat> decks;

  /// Null when nothing has been rated yet, so the UI does not show 0%.
  double? get retention => reviewCount == 0 ? null : successCount / reviewCount;

  factory StudyStats.from(LibrarySnapshot library, DateTime now) {
    final DateTime today = CalendarDate.of(now);
    final DateTime monday = CalendarDate.mondayOf(today);
    final DateTime sunday = CalendarDate.sundayOf(today);
    var due = 0;
    var fresh = 0;
    for (final Flashcard card in library.cards) {
      if (card.schedule.isDueOn(today)) {
        due += 1;
      }
      if (card.schedule.isNew) {
        fresh += 1;
      }
    }
    var todayReviews = 0;
    var weekReviews = 0;
    var successes = 0;
    for (final record in library.records) {
      if (record.rating.isSuccess) {
        successes += 1;
      }
      if (CalendarDate.isSameDay(record.reviewedAt, today)) {
        todayReviews += 1;
      }
      final bool beforeMonday = CalendarDate.isBeforeDay(
        record.reviewedAt,
        monday,
      );
      final bool afterSunday = CalendarDate.isAfterDay(
        record.reviewedAt,
        sunday,
      );
      if (!beforeMonday && !afterSunday) {
        weekReviews += 1;
      }
    }
    final List<Deck> ordered = List<Deck>.of(library.decks)
      ..sort((Deck a, Deck b) => a.createdAt.compareTo(b.createdAt));
    return StudyStats(
      deckCount: library.decks.length,
      cardCount: library.cards.length,
      dueToday: due,
      newCount: fresh,
      reviewsToday: todayReviews,
      reviewsThisWeek: weekReviews,
      successCount: successes,
      reviewCount: library.records.length,
      decks: <DeckStat>[
        for (final Deck deck in ordered)
          DeckStat.from(library, deck, today),
      ],
    );
  }
}

class DeckStat {
  const DeckStat({
    required this.deckId,
    required this.name,
    required this.cardCount,
    required this.dueCount,
    required this.nextDue,
  });

  final String deckId;
  final String name;
  final int cardCount;
  final int dueCount;
  final DateTime? nextDue;

  factory DeckStat.from(LibrarySnapshot library, Deck deck, DateTime today) {
    DateTime? next;
    var cards = 0;
    var due = 0;
    for (final Flashcard card in library.cardsIn(deck.id)) {
      cards += 1;
      if (card.schedule.isDueOn(today)) {
        due += 1;
      }
      if (next == null || card.schedule.due.isBefore(next)) {
        next = card.schedule.due;
      }
    }
    return DeckStat(
      deckId: deck.id,
      name: deck.name,
      cardCount: cards,
      dueCount: due,
      nextDue: next,
    );
  }
}

String formatRetention(double? retention) {
  if (retention == null) {
    return 'No reviews yet';
  }
  return '${(retention * 100).round()}% remembered';
}
