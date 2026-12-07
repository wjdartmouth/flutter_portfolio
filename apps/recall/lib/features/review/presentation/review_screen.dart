import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/status_views.dart';
import '../../library/domain/deck.dart';
import '../../library/domain/flashcard.dart';
import '../../library/domain/library_snapshot.dart';
import '../../library/domain/rating.dart';
import '../../library/presentation/library_controller.dart';
import '../domain/review_session.dart';
import 'review_session_controller.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.deckId});

  final String deckId;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _didStart = false;
  bool _openedSummary = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted || _didStart) {
      return;
    }
    final LibrarySnapshot? library = ref
        .read(libraryControllerProvider)
        .asData
        ?.value;
    if (library == null) {
      return;
    }
    _didStart = true;
    if (library.deck(widget.deckId) == null) {
      return;
    }
    ref.read(reviewSessionProvider.notifier).ensureStarted(widget.deckId);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryControllerProvider, (Object? previous, Object? next) {
      _start();
    });

    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    final ReviewSession? session = ref.watch(reviewSessionProvider);
    final bool finished =
        session != null &&
        session.deckId == widget.deckId &&
        session.isComplete &&
        session.outcomes.isNotEmpty;
    if (finished && !_openedSummary) {
      _openedSummary = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final ReviewSession? current = ref.read(reviewSessionProvider);
        final bool stillFinished =
            current != null &&
            current.deckId == widget.deckId &&
            current.isComplete &&
            current.outcomes.isNotEmpty;
        if (stillFinished) {
          context.push('/decks/${widget.deckId}/review/summary');
        } else {
          _openedSummary = false;
        }
      });
    } else if (!finished) {
      _openedSummary = false;
    }

    return library.when(
      loading: () =>
          const Scaffold(body: LoadingView(label: 'Preparing review')),
      error: (Object error, StackTrace stackTrace) {
        return Scaffold(
          appBar: AppBar(title: const Text('Review')),
          body: ErrorView(
            message: 'Could not load your decks.',
            onRetry: () => ref.invalidate(libraryControllerProvider),
          ),
        );
      },
      data: (LibrarySnapshot snapshot) {
        final Deck? deck = snapshot.deck(widget.deckId);
        if (deck == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Review')),
            body: MessageView(
              title: 'Deck not found',
              body: 'That link does not match a deck on this device.',
              actionLabel: 'Back to decks',
              onAction: () => context.go('/'),
            ),
          );
        }
        final ReviewSession? sitting =
            session != null && session.deckId == widget.deckId ? session : null;
        if (sitting == null) {
          return const Scaffold(body: LoadingView(label: 'Preparing review'));
        }
        if (sitting.isComplete && sitting.outcomes.isEmpty) {
          return Scaffold(
            appBar: AppBar(title: Text(deck.name)),
            body: MessageView(
              title: 'Nothing is due',
              body: 'Every card in this deck is scheduled for a later day.',
              actionLabel: 'Back to deck',
              onAction: () => context.pop(),
            ),
          );
        }
        if (sitting.isComplete) {
          return Scaffold(
            appBar: AppBar(title: Text(deck.name)),
            body: const Center(child: Text('Opening the summary')),
          );
        }
        final Flashcard? card = snapshot.card(sitting.currentCardId!);
        if (card == null) {
          return Scaffold(
            appBar: AppBar(title: Text(deck.name)),
            body: MessageView(
              title: 'Card not found',
              body: 'This card was removed before it could be rated.',
              actionLabel: 'Back to deck',
              onAction: () => context.pop(),
            ),
          );
        }
        return _ReviewBody(deck: deck, card: card, session: sitting);
      },
    );
  }
}

class _ReviewBody extends ConsumerStatefulWidget {
  const _ReviewBody({
    required this.deck,
    required this.card,
    required this.session,
  });

  final Deck deck;
  final Flashcard card;
  final ReviewSession session;

  @override
  ConsumerState<_ReviewBody> createState() => _ReviewBodyState();
}

class _ReviewBodyState extends ConsumerState<_ReviewBody> {
  bool _allowPop = false;

  Future<void> _confirmLeave(bool didPop) async {
    if (didPop || _allowPop) {
      return;
    }
    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Leave this review?'),
          content: const Text('Ratings already given are saved.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Leave'),
            ),
          ],
        );
      },
    );
    if (leave != true || !mounted) {
      return;
    }
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Deck deck = widget.deck;
    final Flashcard card = widget.card;
    final ReviewSession session = widget.session;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final ReviewSessionController controller = ref.read(
      reviewSessionProvider.notifier,
    );

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        _confirmLeave(didPop);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(deck.name),
          actions: <Widget>[
            if (session.outcomes.isNotEmpty)
              IconButton(
                key: const Key('undo-rating'),
                tooltip: 'Undo last rating',
                onPressed: () {
                  controller.undo();
                },
                icon: const Icon(Icons.undo_rounded),
              ),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${session.position} of ${session.length}',
                  style: theme.textTheme.labelLarge,
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Front',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(card.front, style: theme.textTheme.headlineSmall),
                        AnimatedSwitcher(
                          duration: AppMotion.duration(
                            context,
                            const Duration(milliseconds: 220),
                          ),
                          child: session.revealed
                              ? Column(
                                  key: const ValueKey<String>('back'),
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const SizedBox(height: 24),
                                    Divider(color: scheme.outlineVariant),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Back',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      card.back,
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                  ],
                                )
                              : const SizedBox(
                                  key: ValueKey<String>('hidden'),
                                  width: double.infinity,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: session.revealed
                    ? Row(
                        children: <Widget>[
                          for (final Rating rating
                              in Rating.values) ...<Widget>[
                            if (rating != Rating.again)
                              const SizedBox(width: 8),
                            Expanded(child: _RatingButton(rating: rating)),
                          ],
                        ],
                      )
                    : FilledButton(
                        key: const Key('show-answer'),
                        onPressed: controller.reveal,
                        child: const Text('Show answer'),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingButton extends ConsumerWidget {
  const _RatingButton({required this.rating});

  final Rating rating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ButtonStyle? style = switch (rating) {
      Rating.again => OutlinedButton.styleFrom(foregroundColor: scheme.error),
      Rating.hard => null,
      Rating.good => FilledButton.styleFrom(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
      ),
      Rating.easy => null,
    };
    final Widget label = Text(rating.label);
    void onPressed() {
      ref.read(reviewSessionProvider.notifier).rate(rating);
    }

    if (rating == Rating.again || rating == Rating.hard) {
      return OutlinedButton(
        key: Key('rating-${rating.name}'),
        style: style,
        onPressed: onPressed,
        child: label,
      );
    }
    return FilledButton(
      key: Key('rating-${rating.name}'),
      style: style,
      onPressed: onPressed,
      child: label,
    );
  }
}
