import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import '../domain/recent_search.dart';
import '../domain/search_hit.dart';
import '../domain/search_query.dart';
import 'journal_providers.dart';
import 'widgets/highlighted_text.dart';
import 'widgets/note_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(searchQueryProvider).text,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    ref.read(searchQueryProvider.notifier).setText('');
  }

  void _runQuery(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    ref.read(searchQueryProvider.notifier).setText(text);
    unawaited(ref.read(journalActionsProvider).recordRecentSearch(text));
  }

  void _recordSubmit(String value) {
    unawaited(ref.read(journalActionsProvider).recordRecentSearch(value));
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final SearchState query = ref.watch(searchQueryProvider);
    final List<TagWithCount> tags =
        ref.watch(tagsProvider).asData?.value ?? const <TagWithCount>[];
    final bool hasTerms = SearchQuery.terms(query.text).isNotEmpty;

    // A tag chosen earlier may have been deleted since.
    if (query.tagId != null &&
        tags.isNotEmpty &&
        !tags.any((TagWithCount t) => t.tag.id == query.tagId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(searchQueryProvider.notifier).clearTag();
        }
      });
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Search', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Full-text search across titles, notes, and tags.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('search-field'),
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    onChanged: (String value) {
                      ref.read(searchQueryProvider.notifier).setText(value);
                    },
                    onSubmitted: _recordSubmit,
                    decoration: InputDecoration(
                      hintText: 'Search your journal',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: query.text.isEmpty
                          ? null
                          : IconButton(
                              key: const Key('clear-search'),
                              tooltip: 'Clear search',
                              onPressed: _clear,
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            if (tags.isNotEmpty)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: <Widget>[
                    for (final TagWithCount item in tags)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          key: Key('search-tag-${item.tag.name}'),
                          label: Text(item.tag.name),
                          selected: query.tagId == item.tag.id,
                          onSelected: (bool _) {
                            ref
                                .read(searchQueryProvider.notifier)
                                .toggleTag(item.tag.id);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: hasTerms
                  ? _Results(query: query)
                  : _IdleSearch(query: query, onRun: _runQuery),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdleSearch extends ConsumerWidget {
  const _IdleSearch({required this.query, required this.onRun});

  final SearchState query;
  final ValueChanged<String> onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<RecentSearch>> recent = ref.watch(
      recentSearchesProvider,
    );
    return recent.when(
      skipLoadingOnReload: true,
      loading: () => MessageView(
        title: 'Find a note',
        body: query.tagId == null
            ? 'Type a word to search titles, notes, and tags. Matches are highlighted.'
            : 'Type a word to search within the selected tag.',
      ),
      error: (Object error, StackTrace stackTrace) {
        return ErrorView(
          message: 'Recent searches are not available right now.',
          onRetry: () => ref.invalidate(recentSearchesProvider),
        );
      },
      data: (List<RecentSearch> items) {
        if (items.isEmpty) {
          return MessageView(
            title: 'Find a note',
            body: query.tagId == null
                ? 'Type a word to search titles, notes, and tags. Matches are highlighted.'
                : 'Type a word to search within the selected tag.',
          );
        }
        return _RecentSearchList(items: items, onRun: onRun);
      },
    );
  }
}

class _RecentSearchList extends ConsumerWidget {
  const _RecentSearchList({required this.items, required this.onRun});

  final List<RecentSearch> items;
  final ValueChanged<String> onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    return ListView(
      key: const Key('recent-searches'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Recent searches',
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton(
              key: const Key('clear-recent-searches'),
              onPressed: () {
                unawaited(
                  ref.read(journalActionsProvider).clearRecentSearches(),
                );
              },
              child: const Text('Clear'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final RecentSearch item in items)
          ListTile(
            key: Key('recent-search-${item.normalizedQuery}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history_rounded),
            title: Text(item.queryText),
            onTap: () => onRun(item.queryText),
            trailing: IconButton(
              key: Key('delete-recent-search-${item.normalizedQuery}'),
              tooltip: 'Remove ${item.queryText}',
              onPressed: () {
                unawaited(
                  ref
                      .read(journalActionsProvider)
                      .deleteRecentSearch(item.normalizedQuery),
                );
              },
              icon: const Icon(Icons.close_rounded),
            ),
          ),
      ],
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.query});

  final SearchState query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<SearchHit>> results = ref.watch(
      searchResultsProvider,
    );
    return results.when(
      skipLoadingOnReload: true,
      loading: () => const LoadingView(label: 'Searching'),
      error: (Object error, StackTrace stackTrace) {
        return ErrorView(
          message: 'Search is not available right now.',
          onRetry: () => ref.invalidate(searchResultsProvider),
        );
      },
      data: (List<SearchHit> hits) {
        if (hits.isEmpty) {
          return MessageView(
            title: 'No matches',
            body: query.tagId == null
                ? 'No note contains "${query.text.trim()}". Try a shorter word.'
                : 'No note in this tag contains "${query.text.trim()}".',
            actionLabel: query.tagId == null ? null : 'Search all tags',
            onAction: query.tagId == null
                ? null
                : () => ref.read(searchQueryProvider.notifier).clearTag(),
          );
        }
        final String count = hits.length == 1
            ? '1 result'
            : '${hits.length} results';
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          itemCount: hits.length + 1,
          separatorBuilder: (BuildContext context, int index) =>
              const SizedBox(height: 10),
          itemBuilder: (BuildContext context, int index) {
            if (index == 0) {
              return Text(
                count,
                key: const Key('search-result-count'),
                style: theme.textTheme.labelMedium,
              );
            }
            final SearchHit hit = hits[index - 1];
            return NoteCard(
              note: hit.note,
              onOpen: () {
                unawaited(
                  ref
                      .read(journalActionsProvider)
                      .recordRecentSearch(query.text),
                );
                context.push('/notes/${hit.note.id}');
              },
              title: HighlightedText(
                segments: hit.title,
                style: theme.textTheme.titleLarge,
                maxLines: 2,
              ),
              snippet: HighlightedText(
                segments: hit.snippet,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 3,
              ),
            );
          },
        );
      },
    );
  }
}
