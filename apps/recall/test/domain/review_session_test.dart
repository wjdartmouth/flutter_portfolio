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

  void expectUndone(ReviewSession undone, ReviewSession before) {
    expect(undone.queue, before.queue);
    expect(undone.requeued, before.requeued);
    expect(undone.revealed, isTrue);
    expect(undone.outcomes, hasLength(before.outcomes.length));
    expect(undone.length, before.length);
    expect(undone.position, before.position);
    expect(undone.currentCardId, before.currentCardId);
    expect(undone.deckId, before.deckId);
  }

  test('undo with no ratings throws and leaves the sitting unchanged', () {
    final ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[card(id: 'a', due: today)],
    );

    expect(
      session.undo,
      throwsA(
        isA<StateError>().having(
          (StateError error) => error.message,
          'message',
          'No rating to undo.',
        ),
      ),
    );
    expect(session.queue, <String>['a']);
    expect(session.outcomes, isEmpty);
    expect(session.revealed, isFalse);
  });

  test('undo puts a non-Again card back at the front', () {
    final Flashcard first = card(id: 'a', due: today);
    final Flashcard second = card(
      id: 'b',
      due: today,
      createdAt: today.add(const Duration(seconds: 1)),
    );
    final ReviewSession started = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[first, second],
    );
    final ReviewSession before = started.reveal();
    final ReviewStep passed = before.rate(
      card: first,
      rating: Rating.good,
      today: today,
      reviewedAt: today,
      recordId: 'record-good',
    );

    expect(passed.session.queue, <String>['b']);
    expect(passed.session.requeued, isEmpty);
    expect(passed.session.length, before.length);

    final ReviewSession undone = passed.session.undo();
    expectUndone(undone, before);
    expect(undone.requeued, isEmpty);
    expect(passed.session.outcomes.single.recordId, 'record-good');
  });

  test('undo of a first Again drops the requeue', () {
    final Flashcard first = card(id: 'a', due: today);
    final Flashcard second = card(
      id: 'b',
      due: today,
      createdAt: today.add(const Duration(seconds: 1)),
    );
    final ReviewSession before = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[first, second],
    ).reveal();
    final ReviewStep missed = before.rate(
      card: first,
      rating: Rating.again,
      today: today,
      reviewedAt: today,
      recordId: 'record-again',
    );

    expect(missed.session.queue, <String>['b', 'a']);
    expect(missed.session.requeued, <String>{'a'});
    expect(missed.session.length, before.length + 1);
    expect(missed.session.revealed, isFalse);

    final ReviewSession undone = missed.session.undo();
    expectUndone(undone, before);
    expect(undone.queue, <String>['a', 'b']);
    expect(undone.requeued, isEmpty);
    expect(undone.length, 2);
    expect(undone.position, 1);
  });

  test('undo of a second Again keeps requeued and restores the front', () {
    final Flashcard only = card(id: 'a', due: today);
    ReviewSession session = ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[only],
    );
    final ReviewStep first = rate(session, only, Rating.again);
    session = first.session;
    expect(session.queue, <String>['a']);
    expect(session.requeued, <String>{'a'});

    final ReviewSession before = session.reveal();
    final ReviewStep second = before.rate(
      card: first.card,
      rating: Rating.again,
      today: today,
      reviewedAt: today,
      recordId: 'record-again-2',
    );

    expect(second.session.queue, isEmpty);
    expect(second.session.requeued, <String>{'a'});
    expect(second.session.isComplete, isTrue);
    expect(second.session.length, before.length);

    final ReviewSession undone = second.session.undo();
    expectUndone(undone, before);
    expect(undone.queue, <String>['a']);
    expect(undone.requeued, <String>{'a'});
    expect(undone.revealed, isTrue);
    expect(undone.outcomes, hasLength(1));
    expect(undone.outcomes.single.rating, Rating.again);
    expect(undone.length, 2);
    expect(undone.position, 2);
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
