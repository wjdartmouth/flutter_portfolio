import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/widgets/status_views.dart';
import '../domain/deck.dart';
import '../domain/due_label.dart';
import '../domain/flashcard.dart';
import '../domain/library_snapshot.dart';
import 'library_controller.dart';
import 'widgets/deleted_snackbar.dart';

class DeckDetailScreen extends ConsumerWidget {
  const DeckDetailScreen({super.key, required this.deckId});

  final String deckId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    final DateTime today = CalendarDate.of(ref.watch(clockProvider)());

    return library.when(
      loading: () => const Scaffold(body: LoadingView(label: 'Loading deck')),
      error: (Object error, StackTrace stackTrace) {
        return Scaffold(
          appBar: AppBar(),
          body: ErrorView(
            message: 'Could not load your decks.',
            onRetry: () => ref.invalidate(libraryControllerProvider),
          ),
        );
      },
      data: (LibrarySnapshot snapshot) {
        final Deck? deck = snapshot.deck(deckId);
        if (deck == null) {
          return Scaffold(
            appBar: AppBar(),
            body: MessageView(
              title: 'Deck not found',
              body: 'That link does not match a deck on this device.',
              actionLabel: 'Back to decks',
              onAction: () => context.go('/'),
            ),
          );
        }
        final List<Flashcard> cards = snapshot.cardsIn(deckId);
        final int due = snapshot.dueCount(deckId, today);
        return _Detail(deck: deck, cards: cards, due: due, today: today);
      },
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({
    required this.deck,
    required this.cards,
    required this.due,
    required this.today,
  });

  final Deck deck;
  final List<Flashcard> cards;
  final int due;
  final DateTime today;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete this deck?'),
          content: const Text('This removes the deck and every card in it.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    final DeckDeletion? deletion = await controller.deleteDeck(deck.id);
    if (!context.mounted || deletion == null) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    context.go('/');
    showDeckDeletedSnackBar(
      messenger,
      controller: controller,
      deletion: deletion,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String dueCopy = due == 0
        ? 'Nothing due'
        : due == 1
        ? '1 card due'
        : '$due cards due';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Deck'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Edit deck',
            onPressed: () => context.push('/decks/${deck.id}/edit'),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Delete deck',
            onPressed: () => _delete(context, ref),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/decks/${deck.id}/cards/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add a card'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: <Widget>[
          Text(deck.name, style: theme.textTheme.displaySmall),
          if (deck.description.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              deck.description,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            '${cards.length == 1 ? '1 card' : '${cards.length} cards'} · $dueCopy',
            style: theme.textTheme.labelLarge?.copyWith(color: scheme.primary),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            key: const Key('start-review'),
            onPressed: () => context.push('/decks/${deck.id}/review'),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Review'),
          ),
          const SizedBox(height: 28),
          Text('Cards', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          if (cards.isEmpty)
            Text(
              'No cards yet. Add a prompt and an answer to start reviewing.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            for (final Flashcard card in cards) ...<Widget>[
              _CardRow(
                card: card,
                today: today,
                onOpen: () =>
                    context.push('/decks/${deck.id}/cards/${card.id}'),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.card,
    required this.today,
    required this.onOpen,
  });

  final Flashcard card;
  final DateTime today;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String due = describeDue(card.schedule.due, today);
    final String label = card.schedule.isNew ? 'New · $due' : due;

    return Card(
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(card.front, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: card.schedule.isDueOn(today)
                      ? scheme.secondary
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
