import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/rating.dart';
import 'package:recall/features/library/domain/schedule.dart';
import 'package:recall/features/review/domain/review_session.dart';

void main() {
  final DateTime today = DateTime(2026, 12, 14, 9);
  const String deckId = 'deck';

  Flashcard card(String id) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: id,
      back: 'Answer $id',
      createdAt: today,
      schedule: Schedule.fresh(today),
    );
  }

  ReviewSession start(List<String> ids) {
    return ReviewSession.start(
      deckId: deckId,
      today: today,
      cards: <Flashcard>[for (final String id in ids) card(id)],
    );
  }

  ReviewSession rate(ReviewSession session, Rating rating) {
    final Flashcard current = card(session.currentCardId!);
    return session
        .reveal()
        .rate(
          card: current,
          rating: rating,
          today: today,
          reviewedAt: today,
          recordId: 'record-${session.outcomes.length}',
        )
        .session;
  }

  test('nothing removed or added returns the same sitting', () {
    final ReviewSession session = start(<String>['a', 'b']);
    expect(
      identical(
        session.reconcile(removedCardIds: <String>{}, addedCardIds: <String>[]),
        session,
      ),
      isTrue,
    );
  });

  test('removing the current card hides the answer on the next one', () {
    final ReviewSession session = start(<String>['a', 'b', 'c']).reveal();
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{'a'},
      addedCardIds: <String>[],
    );
    expect(next.queue, <String>['b', 'c']);
    expect(next.revealed, isFalse);
  });

  test('removing a later card keeps the revealed answer', () {
    final ReviewSession session = start(<String>['a', 'b', 'c']).reveal();
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{'c'},
      addedCardIds: <String>[],
    );
    expect(next.queue, <String>['a', 'b']);
    expect(next.revealed, isTrue);
  });

  test('removing a rated card drops its rating from the sitting', () {
    ReviewSession session = start(<String>['a', 'b', 'c']);
    session = rate(session, Rating.good); // a
    session = rate(session, Rating.hard); // b
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{'a'},
      addedCardIds: <String>[],
    );
    expect(next.outcomes.map((ReviewOutcome o) => o.cardId), <String>['b']);
    expect(next.queue, <String>['c']);
  });

  test('removing a card requeued by Again drops the copy and the mark', () {
    ReviewSession session = start(<String>['a', 'b']);
    session = rate(session, Rating.again); // a goes to the back
    expect(session.queue, <String>['b', 'a']);
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{'a'},
      addedCardIds: <String>[],
    );
    expect(next.queue, <String>['b']);
    expect(next.requeued, isEmpty);
    expect(next.outcomes, isEmpty);
  });

  test('removing every remaining card finishes the sitting', () {
    ReviewSession session = start(<String>['a', 'b']);
    session = rate(session, Rating.good);
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{'b'},
      addedCardIds: <String>[],
    );
    expect(next.isComplete, isTrue);
    expect(next.outcomes, hasLength(1));
  });

  test('added cards join the end of the queue', () {
    final ReviewSession session = start(<String>['a']);
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{},
      addedCardIds: <String>['new'],
    );
    expect(next.queue, <String>['a', 'new']);
  });

  test('an added card already in the queue or rated is not added twice', () {
    ReviewSession session = start(<String>['a', 'b']);
    session = rate(session, Rating.good); // a rated
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{},
      addedCardIds: <String>['a', 'b'],
    );
    expect(identical(next, session), isTrue);
  });
}
