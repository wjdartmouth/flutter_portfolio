import 'package:flutter/semantics.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/utils/motion.dart';
import '../../../shared/widgets/status_views.dart';
import '../domain/deck.dart';
import '../domain/deck_browser.dart';
import '../domain/library_snapshot.dart';
import 'deck_browser_controller.dart';
import 'library_controller.dart';
import 'widgets/deleted_snackbar.dart';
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

class _DeckList extends ConsumerStatefulWidget {
  const _DeckList({required this.snapshot, required this.today});

  final LibrarySnapshot snapshot;
  final DateTime today;

  @override
  ConsumerState<_DeckList> createState() => _DeckListState();
}

class _DeckListState extends ConsumerState<_DeckList> {
  /// Decks swiped away whose delete has not finished yet.
  final Set<String> _hidden = <String>{};
  Set<String> _seen = <String>{};
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _seen = _ids(widget.snapshot);
    _search = TextEditingController(text: ref.read(deckBrowserProvider).query);
  }

  @override
  void didUpdateWidget(_DeckList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final Set<String> ids = _ids(widget.snapshot);
    _hidden.removeWhere((String id) => ids.contains(id) && !_seen.contains(id));
    _seen = ids;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Set<String> _ids(LibrarySnapshot snapshot) {
    return snapshot.decks.map((Deck deck) => deck.id).toSet();
  }

  Future<void> _deleteDeck(Deck deck) async {
    final LibraryController controller = ref.read(
      libraryControllerProvider.notifier,
    );
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final DeckDeletion? deletion = await controller.deleteDeck(deck.id);
      if (!mounted) {
        return;
      }
      if (deletion == null) {
        _showDeck(deck.id);
        return;
      }
      showDeckDeletedSnackBar(
        messenger,
        controller: controller,
        deletion: deletion,
      );
    } catch (error) {
      _showDeck(deck.id);
      if (mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('Could not delete the deck.'),
            ),
          );
      }
    }
  }

  void _showDeck(String id) {
    if (!mounted) {
      return;
    }
    setState(() => _hidden.remove(id));
  }

  void _clearSearch() {
    _search.clear();
    ref.read(deckBrowserProvider.notifier).setQuery('');
  }

  void _showAll() {
    _search.clear();
    ref.read(deckBrowserProvider.notifier).clearNarrowing();
  }

  @override
  Widget build(BuildContext context) {
    final LibrarySnapshot snapshot = widget.snapshot;
    final DateTime today = widget.today;
    final DeckBrowser browser = ref.watch(deckBrowserProvider);
    final List<DeckEntry> visible = <DeckEntry>[
      for (final DeckEntry entry in ref.watch(visibleDecksProvider))
        if (!_hidden.contains(entry.deck.id)) entry,
    ];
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
          else ...<Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: _BrowserControls(
                  browser: browser,
                  search: _search,
                  onQuery: (String value) {
                    ref.read(deckBrowserProvider.notifier).setQuery(value);
                  },
                  onClearQuery: _clearSearch,
                  onFilter: (DeckFilter filter) {
                    ref.read(deckBrowserProvider.notifier).setFilter(filter);
                  },
                  onSort: (DeckSort sort) {
                    ref.read(deckBrowserProvider.notifier).setSort(sort);
                  },
                ),
              ),
            ),
            if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _NoMatches(browser: browser, onShowAll: _showAll),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (BuildContext context, int index) {
                    return const SizedBox(height: 12);
                  },
                  itemBuilder: (BuildContext context, int index) {
                    final DeckEntry entry = visible[index];
                    final Deck deck = entry.deck;
                    return _DismissibleDeck(
                      key: ValueKey<String>('deck-${deck.id}'),
                      deck: deck,
                      onDismissed: () {
                        setState(() => _hidden.add(deck.id));
                        unawaited(_deleteDeck(deck));
                      },
                      child: _DeckTile(
                        deck: deck,
                        cardCount: entry.cardCount,
                        dueCount: entry.dueCount,
                        onOpen: () => context.push('/decks/${deck.id}'),
                      ),
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BrowserControls extends StatelessWidget {
  const _BrowserControls({
    required this.browser,
    required this.search,
    required this.onQuery,
    required this.onClearQuery,
    required this.onFilter,
    required this.onSort,
  });

  final DeckBrowser browser;
  final TextEditingController search;
  final ValueChanged<String> onQuery;
  final VoidCallback onClearQuery;
  final ValueChanged<DeckFilter> onFilter;
  final ValueChanged<DeckSort> onSort;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          key: const Key('deck-search'),
          controller: search,
          textInputAction: TextInputAction.search,
          onChanged: onQuery,
          onTapOutside: (PointerDownEvent _) {
            FocusManager.instance.primaryFocus?.unfocus();
          },
          decoration: InputDecoration(
            hintText: 'Search decks',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: browser.query.isEmpty
                ? null
                : IconButton(
                    key: const Key('deck-search-clear'),
                    tooltip: 'Clear search',
                    onPressed: onClearQuery,
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  for (final DeckFilter filter in DeckFilter.values)
                    ChoiceChip(
                      key: Key('deck-filter-${filter.name}'),
                      label: Text(filter.label),
                      selected: browser.filter == filter,
                      onSelected: (bool _) => onFilter(filter),
                    ),
                ],
              ),
            ),
            PopupMenuButton<DeckSort>(
              key: const Key('deck-sort'),
              tooltip: 'Sort decks: ${browser.sort.label}',
              initialValue: browser.sort,
              onSelected: onSort,
              itemBuilder: (BuildContext context) {
                return <PopupMenuEntry<DeckSort>>[
                  for (final DeckSort sort in DeckSort.values)
                    CheckedPopupMenuItem<DeckSort>(
                      key: Key('deck-sort-${sort.name}'),
                      value: sort,
                      checked: browser.sort == sort,
                      child: Text(sort.label),
                    ),
                ];
              },
              icon: Icon(
                Icons.sort_rounded,
                color: browser.sort == DeckSort.added
                    ? null
                    : theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.browser, required this.onShowAll});

  final DeckBrowser browser;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final String query = browser.query.trim();
    final String title;
    final String body;
    if (query.isNotEmpty && browser.filter == DeckFilter.due) {
      title = 'No decks with due cards match';
      body = 'Nothing due today matches "$query".';
    } else if (query.isNotEmpty) {
      title = 'No matching decks';
      body = 'No deck name or description matches "$query".';
    } else {
      title = 'Nothing is due';
      body = 'No deck has a card due today.';
    }
    return MessageView(
      title: title,
      body: body,
      actionLabel: 'Show all decks',
      onAction: onShowAll,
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

/// Swipe left to delete a deck, with undo from the snackbar.
class _DismissibleDeck extends StatelessWidget {
  const _DismissibleDeck({
    super.key,
    required this.deck,
    required this.onDismissed,
    required this.child,
  });

  final Deck deck;
  final VoidCallback onDismissed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool reduce = AppMotion.reduce(context);
    return Semantics(
      customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
        CustomSemanticsAction(label: 'Delete ${deck.name}'): onDismissed,
      },
      child: Dismissible(
        key: ValueKey<String>('dismiss-deck-${deck.id}'),
        direction: DismissDirection.endToStart,
        movementDuration: AppMotion.duration(
          context,
          const Duration(milliseconds: 200),
        ),
        resizeDuration: reduce ? null : const Duration(milliseconds: 280),
        background: const _DeleteBackdrop(),
        onDismissed: (DismissDirection _) => onDismissed(),
        child: child,
      ),
    );
  }
}

class _DeleteBackdrop extends StatelessWidget {
  const _DeleteBackdrop();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.delete_outline_rounded,
                color: scheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Text(
                'Delete',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ],
          ),
        ),
      ),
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
