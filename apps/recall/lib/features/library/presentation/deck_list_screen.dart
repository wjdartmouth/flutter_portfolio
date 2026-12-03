import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/widgets/status_views.dart';
import '../domain/deck.dart';
import '../domain/library_snapshot.dart';
import 'library_controller.dart';
import 'widgets/empty_decks.dart';
import 'widgets/theme_mode_button.dart';

class DeckListScreen extends ConsumerWidget {
  const DeckListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    final DateTime today = CalendarDate.of(ref.watch(clockProvider)());

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: library.when(
          loading: () => const LoadingView(label: 'Loading decks'),
          error: (Object error, StackTrace stackTrace) {
            return ErrorView(
              message: 'Could not load your decks.',
              onRetry: () {
                ref.invalidate(libraryControllerProvider);
              },
            );
          },
          data: (LibrarySnapshot snapshot) {
            return _DeckList(snapshot: snapshot, today: today);
          },
        ),
      ),
    );
  }
}

class _DeckList extends ConsumerWidget {
  const _DeckList({required this.snapshot, required this.today});

  final LibrarySnapshot snapshot;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int due = snapshot.decks.fold<int>(0, (int total, Deck deck) {
      return total + snapshot.dueCount(deck.id, today);
    });
    final String summary = snapshot.decks.isEmpty
        ? 'Add a deck to start a review.'
        : due == 0
        ? 'Nothing due today.'
        : due == 1
        ? '1 card due today.'
        : '$due cards due today.';

    return Scaffold(
      floatingActionButton: snapshot.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/decks/new'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a deck'),
            ),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: _Header(summary: summary)),
                  const ThemeModeButton(),
                ],
              ),
            ),
          ),
          if (snapshot.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyDecks(onAdd: () => context.push('/decks/new')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              sliver: SliverList.separated(
                itemCount: snapshot.decks.length,
                separatorBuilder: (BuildContext context, int index) {
                  return const SizedBox(height: 12);
                },
                itemBuilder: (BuildContext context, int index) {
                  final Deck deck = snapshot.decks[index];
                  final int cards = snapshot.cardsIn(deck.id).length;
                  final int deckDue = snapshot.dueCount(deck.id, today);
                  return _DeckTile(
                    deck: deck,
                    cardCount: cards,
                    dueCount: deckDue,
                    onOpen: () => context.push('/decks/${deck.id}'),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.summary});

  final String summary;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Recall',
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.primary,
            fontFamily: 'Fraunces',
            fontStyle: FontStyle.italic,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        Text('Decks', style: theme.textTheme.displaySmall),
        const SizedBox(height: 12),
        Text(
          summary,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DeckTile extends StatelessWidget {
  const _DeckTile({
    required this.deck,
    required this.cardCount,
    required this.dueCount,
    required this.onOpen,
  });

  final Deck deck;
  final int cardCount;
  final int dueCount;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String cards = cardCount == 1 ? '1 card' : '$cardCount cards';
    final String due = dueCount == 0
        ? 'Nothing due'
        : dueCount == 1
        ? '1 due'
        : '$dueCount due';

    return Card(
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(deck.name, style: theme.textTheme.titleLarge),
                    if (deck.description.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        deck.description,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '$cards · $due',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: dueCount == 0
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
