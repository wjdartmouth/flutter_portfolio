import 'package:flutter/foundation.dart';

import 'deck.dart';

/// Which decks the deck list shows.
enum DeckFilter {
  all('All decks'),
  due('Due today');

  const DeckFilter(this.label);

  final String label;
}

/// How the deck list orders decks. Ties fall back to the library order.
enum DeckSort {
  added('Date added'),
  name('Name'),
  dueFirst('Most due first');

  const DeckSort(this.label);

  final String label;
}

/// The search text, filter, and sort the user picked on the deck list.
@immutable
class DeckBrowser {
  const DeckBrowser({
    this.query = '',
    this.filter = DeckFilter.all,
    this.sort = DeckSort.added,
  });

  final String query;
  final DeckFilter filter;
  final DeckSort sort;

  /// True when search or the filter narrows the list. Sort alone does not.
  bool get isNarrowed => query.trim().isNotEmpty || filter != DeckFilter.all;

  DeckBrowser copyWith({String? query, DeckFilter? filter, DeckSort? sort}) {
    return DeckBrowser(
      query: query ?? this.query,
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DeckBrowser &&
        other.query == query &&
        other.filter == filter &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(query, filter, sort);
}

/// One deck with the counts the list needs to filter and sort it.
@immutable
class DeckEntry {
  const DeckEntry({
    required this.deck,
    required this.cardCount,
    required this.dueCount,
  });

  final Deck deck;
  final int cardCount;
  final int dueCount;
}

/// Applies [browser] to [entries] without changing [entries] itself.
///
/// Search matches the deck name or description, ignoring case and surrounding
/// spaces. "Due today" keeps decks with at least one due card.
List<DeckEntry> browseDecks(List<DeckEntry> entries, DeckBrowser browser) {
  final String needle = browser.query.trim().toLowerCase();
  final List<int> order = <int>[
    for (var i = 0; i < entries.length; i++)
      if (_matches(entries[i], needle, browser.filter)) i,
  ];
  order.sort((int a, int b) {
    final int ranked = _compare(entries[a], entries[b], browser.sort);
    return ranked != 0 ? ranked : a.compareTo(b);
  });
  return <DeckEntry>[for (final int i in order) entries[i]];
}

bool _matches(DeckEntry entry, String needle, DeckFilter filter) {
  if (filter == DeckFilter.due && entry.dueCount == 0) {
    return false;
  }
  if (needle.isEmpty) {
    return true;
  }
  return entry.deck.name.toLowerCase().contains(needle) ||
      entry.deck.description.toLowerCase().contains(needle);
}

int _compare(DeckEntry a, DeckEntry b, DeckSort sort) {
  return switch (sort) {
    DeckSort.added => 0,
    DeckSort.name => a.deck.name.toLowerCase().compareTo(
      b.deck.name.toLowerCase(),
    ),
    DeckSort.dueFirst => b.dueCount.compareTo(a.dueCount),
  };
}
