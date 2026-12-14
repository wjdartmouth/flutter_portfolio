import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../domain/deck.dart';
import '../domain/deck_browser.dart';
import '../domain/library_snapshot.dart';
import 'library_controller.dart';

/// Search, filter, and sort on the deck list.
///
/// It is kept while the user opens a deck or switches to Stats, and resets
/// when the app restarts.
final deckBrowserProvider =
    NotifierProvider<DeckBrowserController, DeckBrowser>(
      DeckBrowserController.new,
    );

class DeckBrowserController extends Notifier<DeckBrowser> {
  @override
  DeckBrowser build() => const DeckBrowser();

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }

  void setFilter(DeckFilter filter) {
    state = state.copyWith(filter: filter);
  }

  void setSort(DeckSort sort) {
    state = state.copyWith(sort: sort);
  }

  /// Clears the search and the filter, and keeps the sort.
  void clearNarrowing() {
    state = state.copyWith(query: '', filter: DeckFilter.all);
  }
}

/// Decks to show on the deck list, after search, filter, and sort.
final visibleDecksProvider = Provider<List<DeckEntry>>((Ref ref) {
  final LibrarySnapshot? library = ref
      .watch(libraryControllerProvider)
      .asData
      ?.value;
  if (library == null) {
    return const <DeckEntry>[];
  }
  final DeckBrowser browser = ref.watch(deckBrowserProvider);
  final DateTime today = CalendarDate.of(ref.watch(clockProvider)());
  final List<DeckEntry> entries = <DeckEntry>[
    for (final Deck deck in library.decks)
      DeckEntry(
        deck: deck,
        cardCount: library.cardsIn(deck.id).length,
        dueCount: library.dueCount(deck.id, today),
      ),
  ];
  return browseDecks(entries, browser);
});
