import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/widgets/status_views.dart';
import '../../library/domain/due_label.dart';
import '../../library/domain/library_snapshot.dart';
import '../../library/domain/rating.dart';
import '../../library/presentation/library_controller.dart';
import '../domain/review_session.dart';
import 'review_session_controller.dart';

class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({super.key, required this.deckId});

  final String deckId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ReviewSession? session = ref.watch(reviewSessionProvider);
    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    final bool ready =
        session != null &&
        session.deckId == deckId &&
        session.isComplete &&
        session.outcomes.isNotEmpty;

    if (session == null || !ready) {
      return Scaffold(
        appBar: AppBar(title: const Text('Session summary')),
        body: MessageView(
          title: 'This session is no longer open',
          body: 'Start a review from the deck to record a new sitting.',
          actionLabel: 'Back to deck',
          onAction: () => context.go('/decks/$deckId'),
        ),
      );
    }
    final ReviewSession sitting = session;

    final DateTime today = CalendarDate.of(ref.watch(clockProvider)());
    final String deckName = library.asData?.value.deck(deckId)?.name ?? 'Deck';
    DateTime? soonest;
    for (final ReviewOutcome outcome in sitting.outcomes) {
      if (soonest == null || outcome.after.due.isBefore(soonest)) {
        soonest = outcome.after.due;
      }
    }
    final int cards = sitting.outcomes
        .map((ReviewOutcome outcome) => outcome.cardId)
        .toSet()
        .length;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Session summary')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: <Widget>[
          Text(
            deckName,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.primary,
              fontFamily: 'Fraunces',
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 8),
          Text('Sitting complete', style: theme.textTheme.displaySmall),
          const SizedBox(height: 12),
          Text(
            '${sitting.outcomes.length} ratings across $cards ${cards == 1 ? 'card' : 'cards'}.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: <Widget>[
              for (final Rating rating in Rating.values) ...<Widget>[
                if (rating != Rating.again) const SizedBox(width: 8),
                Expanded(
                  child: _CountTile(
                    label: rating.label,
                    count: sitting.countOf(rating),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          if (soonest != null)
            Text(
              'Next review ${describeDue(soonest, today).toLowerCase()}.',
              style: theme.textTheme.titleMedium,
            ),
          const SizedBox(height: 28),
          OutlinedButton(
            key: const Key('undo-last-rating'),
            onPressed: () {
              final Future<void>? pending = ref
                  .read(reviewSessionProvider.notifier)
                  .undo();
              if (pending != null) {
                context.pop();
              }
            },
            child: const Text('Undo last rating'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('back-to-deck'),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/decks/$deckId');
              }
            },
            child: const Text('Back to deck'),
          ),
        ],
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: <Widget>[
            Text('$count', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(label, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
