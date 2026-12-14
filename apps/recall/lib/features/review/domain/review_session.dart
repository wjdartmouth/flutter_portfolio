import 'package:flutter/foundation.dart';

import '../../../shared/utils/calendar_date.dart';
import '../../library/domain/flashcard.dart';
import '../../library/domain/rating.dart';
import '../../library/domain/review_record.dart';
import '../../library/domain/schedule.dart';
import 'sm2.dart';

/// One rating inside a sitting, including the schedule before and after it.
@immutable
class ReviewOutcome {
  const ReviewOutcome({
    required this.cardId,
    required this.rating,
    required this.before,
    required this.after,
    required this.recordId,
  });

  final String cardId;
  final Rating rating;
  final Schedule before;
  final Schedule after;

  /// Id of the [ReviewRecord] written for this rating, so undo can drop it.
  final String recordId;
}

/// The result of rating the current card.
@immutable
class ReviewStep {
  const ReviewStep({
    required this.session,
    required this.card,
    required this.record,
  });

  final ReviewSession session;
  final Flashcard card;
  final ReviewRecord record;
}

/// In-memory review sitting. Persistence is applied by the caller.
///
/// Cards due today or earlier start in [queue], oldest due date first.
/// The current card is [queue]'s first item. The answer stays hidden until
/// [reveal]. Rating is only valid after that.
///
/// Again schedules the miss with SM-2 and, the first time it happens for
/// that card in this sitting, places the card at the end of [queue] so it
/// is seen once more. A second Again does not requeue it. The schedule saved
/// is always the schedule produced by the latest rating.
/// [undo] reverses that latest rating and puts the card back at the front.
@immutable
class ReviewSession {
  const ReviewSession({
    required this.deckId,
    required this.queue,
    required this.requeued,
    required this.revealed,
    required this.outcomes,
  });

  final String deckId;
  final List<String> queue;
  final Set<String> requeued;
  final bool revealed;
  final List<ReviewOutcome> outcomes;

  bool get isComplete => queue.isEmpty;

  String? get currentCardId => queue.isEmpty ? null : queue.first;

  int get position {
    if (isComplete) {
      return outcomes.length;
    }
    return outcomes.length + 1;
  }

  int get length => outcomes.length + queue.length;

  int countOf(Rating rating) {
    var count = 0;
    for (final ReviewOutcome outcome in outcomes) {
      if (outcome.rating == rating) {
        count += 1;
      }
    }
    return count;
  }

  /// Due cards only. A card due tomorrow waits.
  factory ReviewSession.start({
    required String deckId,
    required List<Flashcard> cards,
    required DateTime today,
  }) {
    final DateTime day = CalendarDate.of(today);
    final List<Flashcard> due =
        cards
            .where(
              (Flashcard card) =>
                  card.deckId == deckId && card.schedule.isDueOn(day),
            )
            .toList()
          ..sort((Flashcard a, Flashcard b) {
            final int byDue = a.schedule.due.compareTo(b.schedule.due);
            if (byDue != 0) {
              return byDue;
            }
            final int byCreated = a.createdAt.compareTo(b.createdAt);
            if (byCreated != 0) {
              return byCreated;
            }
            return a.id.compareTo(b.id);
          });
    return ReviewSession(
      deckId: deckId,
      queue: due.map((Flashcard card) => card.id).toList(),
      requeued: <String>{},
      revealed: false,
      outcomes: const <ReviewOutcome>[],
    );
  }

  ReviewSession reveal() {
    if (isComplete || revealed) {
      return this;
    }
    return ReviewSession(
      deckId: deckId,
      queue: queue,
      requeued: requeued,
      revealed: true,
      outcomes: outcomes,
    );
  }

  /// Rates [card], which must be the current card, after [reveal].
  ReviewStep rate({
    required Flashcard card,
    required Rating rating,
    required DateTime today,
    required DateTime reviewedAt,
    required String recordId,
  }) {
    if (isComplete || currentCardId != card.id) {
      throw StateError('No current card to rate.');
    }
    if (!revealed) {
      throw StateError('Show the answer before rating.');
    }
    final Schedule next = Sm2.apply(
      schedule: card.schedule,
      rating: rating,
      today: today,
    );
    final List<String> rest = queue.sublist(1);
    final Set<String> seen = Set<String>.of(requeued);
    if (rating == Rating.again && !seen.contains(card.id)) {
      rest.add(card.id);
      seen.add(card.id);
    }
    final ReviewOutcome outcome = ReviewOutcome(
      cardId: card.id,
      rating: rating,
      before: card.schedule,
      after: next,
      recordId: recordId,
    );
    return ReviewStep(
      session: ReviewSession(
        deckId: deckId,
        queue: rest,
        requeued: seen,
        revealed: false,
        outcomes: <ReviewOutcome>[...outcomes, outcome],
      ),
      card: card.copyWith(schedule: next),
      record: ReviewRecord(
        id: recordId,
        deckId: deckId,
        cardId: card.id,
        rating: rating,
        reviewedAt: reviewedAt,
      ),
    );
  }

  /// Brings a sitting back in line with the library after cards changed.
  ///
  /// Cards that left the deck, in [removedCardIds], drop out of the queue and
  /// take their ratings in this sitting with them, so an undone rating can
  /// never bring back a card that no longer exists. Cards in [addedCardIds]
  /// that are due join the end of the queue, unless they were already rated.
  ///
  /// If the current card is removed, the next card starts with its answer
  /// hidden. Returns this sitting unchanged when nothing needs to move.
  ReviewSession reconcile({
    required Set<String> removedCardIds,
    required List<String> addedCardIds,
  }) {
    final Set<String> rated = <String>{
      for (final ReviewOutcome outcome in outcomes) outcome.cardId,
    };
    final List<String> keptQueue = <String>[
      for (final String id in queue)
        if (!removedCardIds.contains(id)) id,
    ];
    final List<ReviewOutcome> keptOutcomes = <ReviewOutcome>[
      for (final ReviewOutcome outcome in outcomes)
        if (!removedCardIds.contains(outcome.cardId)) outcome,
    ];
    final Set<String> present = <String>{...keptQueue, ...rated};
    final List<String> joined = <String>[
      for (final String id in addedCardIds)
        if (!present.contains(id) && !removedCardIds.contains(id)) id,
    ];
    if (keptQueue.length == queue.length &&
        keptOutcomes.length == outcomes.length &&
        joined.isEmpty) {
      return this;
    }
    final bool currentGone =
        queue.isNotEmpty && removedCardIds.contains(queue.first);
    return ReviewSession(
      deckId: deckId,
      queue: <String>[...keptQueue, ...joined],
      requeued: <String>{
        for (final String id in requeued)
          if (!removedCardIds.contains(id)) id,
      },
      revealed: currentGone ? false : revealed,
      outcomes: keptOutcomes,
    );
  }

  /// Reverses the latest [rate] and reveals that card so it can be rated again.
  ///
  /// A first Again both appended the card and marked it in [requeued]; undo
  /// drops that copy and the mark. A second Again did not append, so [requeued]
  /// stays as it was. Throws [StateError] when this sitting has no ratings.
  ReviewSession undo() {
    if (outcomes.isEmpty) {
      throw StateError('No rating to undo.');
    }
    final ReviewOutcome last = outcomes.last;
    final List<String> restored = List<String>.of(queue);
    final Set<String> restoredRequeued = Set<String>.of(requeued);
    if (last.rating == Rating.again) {
      final int appended = restored.lastIndexOf(last.cardId);
      if (appended >= 0) {
        restored.removeAt(appended);
        restoredRequeued.remove(last.cardId);
      }
    }
    restored.insert(0, last.cardId);
    return ReviewSession(
      deckId: deckId,
      queue: restored,
      requeued: restoredRequeued,
      revealed: true,
      outcomes: outcomes.sublist(0, outcomes.length - 1),
    );
  }
}
