import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/review/domain/review_session.dart';
import 'package:recall/shared/utils/calendar_date.dart';

void main() {
  final DateTime today = DateTime(2026, 12, 3, 9, 30);
  const String deckId = 'deck';

  Flashcard card({
    required String id,
    required DateTime due,
    DateTime? createdAt,
  }) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: id,
      back: 'Answer $id',
      createdAt: createdAt ?? today,
      schedule: Schedule.fresh(due),
    );
  }

  ReviewStep rate(ReviewSession session, Flashcard current, Rating rating) {
    return session.reveal().rate(
      card: current,
      rating: rating,
      today: today,
      reviewedAt: today,
      recordId: 'record-${session.outcomes.length}',
    );
  }

  test('starts with due cards only, earliest due date first', () {
    final ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[
        card(id: 'later', due: today),
        card(id: 'future', due: DateTime(2026, 12, 5)),
        card(
          id: 'overdue',
          due: DateTime(2026, 12, 1),
          createdAt: today.subtract(const Duration(days: 2)),
        ),
        Flashcard(
          id: 'other-deck',
          deckId: 'elsewhere',
          front: 'nope',
          back: 'nope',
          createdAt: today,
          schedule: Schedule.fresh(today),
        ),
      ],
    );

    expect(session.queue, <String>['overdue', 'later']);
    expect(session.revealed, isFalse);
    expect(session.isComplete, isFalse);
    expect(session.position, 1);
    expect(session.length, 2);
  });

  test('rating before the answer is shown is rejected', () {
    final Flashcard current = card(id: 'a', due: today);
    final ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[current],
    );

    expect(
      () => session.rate(
        card: current,
        rating: Rating.good,
        today: today,
        reviewedAt: today,
        recordId: 'r',
      ),
      throwsStateError,
    );
  });

  test('Good removes the card and Again shows it once more', () {
    final Flashcard first = card(id: 'a', due: today);
    final Flashcard second = card(
      id: 'b',
      due: today,
      createdAt: today.add(const Duration(seconds: 1)),
    );
    ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[first, second],
    );

    final ReviewStep missed = rate(session, first, Rating.again);
    session = missed.session;
    expect(session.queue, <String>['b', 'a']);
    expect(session.requeued, <String>{'a'});
    expect(session.revealed, isFalse);
    expect(missed.card.schedule.lapses, 1);
    expect(missed.card.schedule.repetitions, 0);
    expect(missed.record.rating, Rating.again);

    final ReviewStep passed = rate(session, second, Rating.good);
    session = passed.session;
    expect(session.queue, <String>['a']);
    expect(passed.card.schedule.repetitions, 1);
    expect(
      CalendarDate.isSameDay(passed.card.schedule.due, DateTime(2026, 12, 4)),
      isTrue,
    );

    final ReviewStep missedAgain = rate(session, missed.card, Rating.again);
    session = missedAgain.session;
    expect(session.queue, isEmpty);
    expect(session.isComplete, isTrue);
    expect(session.requeued, <String>{'a'});
    expect(missedAgain.card.schedule.lapses, 2);
    expect(session.outcomes, hasLength(3));
    expect(session.countOf(Rating.again), 2);
    expect(session.countOf(Rating.good), 1);
  });

  test('an empty due list is a finished sitting with no ratings', () {
    final ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[card(id: 'future', due: DateTime(2026, 12, 8))],
    );

    expect(session.isComplete, isTrue);
    expect(session.outcomes, isEmpty);
  });
}
