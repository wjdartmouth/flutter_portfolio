import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/review_record.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/stats/domain/study_stats.dart';

void main() {
  final DateTime thursday = DateTime(2026, 12, 3, 9, 30);

  Flashcard card({
    required String id,
    required String deckId,
    required DateTime due,
    bool fresh = true,
  }) {
    final Schedule schedule = fresh
        ? Schedule.fresh(due)
        : Schedule(
            ease: 2.5,
            intervalDays: 4,
            repetitions: 2,
            due: due,
            lapses: 0,
          );
    return Flashcard(
      id: id,
      deckId: deckId,
      front: id,
      back: 'back',
      createdAt: thursday,
      schedule: schedule,
    );
  }

  test('retention is null until something has been rated', () {
    final StudyStats stats = StudyStats.from(
      LibrarySnapshot(
        decks: <Deck>[
          Deck(id: 'd', name: 'Algorithms', createdAt: thursday),
        ],
        cards: <Flashcard>[card(id: 'c', deckId: 'd', due: thursday)],
      ),
      thursday,
    );

    expect(stats.retention, isNull);
    expect(formatRetention(stats.retention), 'No reviews yet');
    expect(stats.dueToday, 1);
    expect(stats.newCount, 1);
    expect(stats.reviewsToday, 0);
    expect(stats.decks.single.dueCount, 1);
  });

  test('counts today, the Monday week, and remembered ratings', () {
    final LibrarySnapshot library = LibrarySnapshot(
      decks: <Deck>[
        Deck(id: 'd', name: 'Algorithms', createdAt: thursday),
      ],
      cards: <Flashcard>[
        card(id: 'due', deckId: 'd', due: thursday),
        card(id: 'later', deckId: 'd', due: DateTime(2026, 12, 9), fresh: false),
      ],
      records: <ReviewRecord>[
        ReviewRecord(
          id: 'r1',
          deckId: 'd',
          cardId: 'due',
          rating: Rating.good,
          reviewedAt: thursday,
        ),
        ReviewRecord(
          id: 'r2',
          deckId: 'd',
          cardId: 'due',
          rating: Rating.again,
          reviewedAt: DateTime(2026, 11, 30, 8),
        ),
        ReviewRecord(
          id: 'r3',
          deckId: 'd',
          cardId: 'due',
          rating: Rating.easy,
          reviewedAt: DateTime(2026, 12, 6, 18),
        ),
        ReviewRecord(
          id: 'r4',
          deckId: 'd',
          cardId: 'due',
          rating: Rating.good,
          reviewedAt: DateTime(2026, 11, 29, 12),
        ),
      ],
    );

    final StudyStats stats = StudyStats.from(library, thursday);

    expect(stats.reviewsToday, 1);
    expect(stats.reviewsThisWeek, 3);
    expect(stats.successCount, 3);
    expect(stats.reviewCount, 4);
    expect(stats.retention, 0.75);
    expect(formatRetention(stats.retention), '75% remembered');
    expect(stats.dueToday, 1);
    expect(stats.newCount, 1);
    expect(stats.decks.single.nextDue, DateTime(2026, 12, 3));
  });
}
