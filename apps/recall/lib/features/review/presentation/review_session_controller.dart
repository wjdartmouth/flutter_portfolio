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

  /// The deck's card ids as of the last time the sitting was checked.
  Set<String>? _knownCards;

  @override
  ReviewSession? build() {
    ref.listen<AsyncValue<LibrarySnapshot>>(libraryControllerProvider, (
      AsyncValue<LibrarySnapshot>? previous,
      AsyncValue<LibrarySnapshot> next,
    ) {
      final LibrarySnapshot? library = next.asData?.value;
      if (library != null) {
        _syncWithLibrary(library);
      }
    });
    return null;
  }

  /// Follows edits made while a sitting is open or waiting to resume.
  ///
  /// A deleted card leaves the queue. A card added to the deck joins it when
  /// it is due. While the deck itself is missing, the sitting is kept as it
  /// is, so undoing a deck delete brings the sitting back unchanged.
  void _syncWithLibrary(LibrarySnapshot library) {
    final ReviewSession? session = state;
    if (session == null) {
      _knownCards = null;
      return;
    }
    if (session.isComplete || library.deck(session.deckId) == null) {
      return;
    }
    final Set<String> ids = _cardIds(library, session.deckId);
    final Set<String> known = _knownCards ?? ids;
    _knownCards = ids;
    final DateTime day = _now;
    final List<String> added = <String>[
      for (final Flashcard card in library.cardsIn(session.deckId))
        if (!known.contains(card.id) && card.schedule.isDueOn(day)) card.id,
    ];
    final ReviewSession next = session.reconcile(
      removedCardIds: <String>{
        for (final String id in <String>{...session.queue, ...known})
          if (!ids.contains(id)) id,
      },
      addedCardIds: added,
    );
    if (!identical(next, session)) {
      state = next;
    }
  }

  static Set<String> _cardIds(LibrarySnapshot library, String deckId) {
    return <String>{
      for (final Flashcard card in library.cards)
        if (card.deckId == deckId) card.id,
    };
  }

  DateTime get _now => ref.read(clockProvider)();

  IdGenerator get _ids => ref.read(idGeneratorProvider);

  /// Resumes an incomplete sitting for [deckId].
  ///
  /// Starts fresh only when there is no sitting, the sitting belongs to
  /// another deck, or that sitting is already complete.
  void ensureStarted(String deckId) {
    final ReviewSession? current = state;
    if (current != null && current.deckId == deckId && !current.isComplete) {
      final LibrarySnapshot? library = ref
          .read(libraryControllerProvider)
          .asData
          ?.value;
      if (library != null) {
        _syncWithLibrary(library);
      }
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
    _knownCards = _cardIds(library, deckId);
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

  /// Reverses the latest rating in this sitting and restores its schedule.
  ///
  /// Returns null when there is nothing to undo or a rate or undo is already
  /// in flight, so the caller does not pop away from a sitting that did not
  /// change. The session updates before the save, and [_busy] stays set until
  /// that save finishes.
  Future<void>? undo() {
    if (_busy) {
      return null;
    }
    final ReviewSession? session = state;
    if (session == null || session.outcomes.isEmpty) {
      return null;
    }
    final ReviewOutcome last = session.outcomes.last;
    _busy = true;
    state = session.undo();
    return _revert(last);
  }

  Future<void> _revert(ReviewOutcome last) async {
    try {
      await ref
          .read(libraryControllerProvider.notifier)
          .revertReview(
            cardId: last.cardId,
            schedule: last.before,
            recordId: last.recordId,
          );
    } finally {
      _busy = false;
    }
  }
}
