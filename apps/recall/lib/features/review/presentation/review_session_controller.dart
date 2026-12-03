import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/id_generator.dart';
import '../../../app/providers.dart';
import '../../library/domain/flashcard.dart';
import '../../library/domain/library_snapshot.dart';
import '../../library/domain/rating.dart';
import '../../library/presentation/library_controller.dart';
import '../domain/review_session.dart';

/// The one sitting in progress. Recall studies a single deck at a time.
final reviewSessionProvider =
    NotifierProvider<ReviewSessionController, ReviewSession?>(
      ReviewSessionController.new,
    );

class ReviewSessionController extends Notifier<ReviewSession?> {
  bool _busy = false;

  @override
  ReviewSession? build() => null;

  DateTime get _now => ref.read(clockProvider)();

  IdGenerator get _ids => ref.read(idGeneratorProvider);

  /// Starts a sitting for [deckId]. A completed sitting is replaced only when
  /// [restart] is set, which the review screen does once per visit.
  void ensureStarted(String deckId, {bool restart = false}) {
    final ReviewSession? current = state;
    if (!restart && current != null) {
      return;
    }
    final LibrarySnapshot? library = ref
        .read(libraryControllerProvider)
        .asData
        ?.value;
    if (library == null || library.deck(deckId) == null) {
      return;
    }
    state = ReviewSession.start(
      deckId: deckId,
      cards: library.cards,
      today: _now,
    );
  }

  void reveal() {
    final ReviewSession? session = state;
    if (session == null) {
      return;
    }
    state = session.reveal();
  }

  Future<void> rate(Rating rating) async {
    if (_busy) {
      return;
    }
    final ReviewSession? session = state;
    if (session == null || !session.revealed || session.currentCardId == null) {
      return;
    }
    final LibrarySnapshot? library = ref
        .read(libraryControllerProvider)
        .asData
        ?.value;
    final Flashcard? card = library?.card(session.currentCardId!);
    if (card == null) {
      return;
    }
    final ReviewStep step = session.rate(
      card: card,
      rating: rating,
      today: _now,
      reviewedAt: _now,
      recordId: _ids.next('review'),
    );
    _busy = true;
    state = step.session;
    try {
      await ref
          .read(libraryControllerProvider.notifier)
          .applyReview(card: step.card, record: step.record);
    } finally {
      _busy = false;
    }
  }
}
