import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/deck_browser.dart';

void main() {
  DeckEntry entry(
    String id,
    String name, {
    String description = '',
    int due = 0,
  }) {
    return DeckEntry(
      deck: Deck(
        id: id,
        name: name,
        description: description,
        createdAt: DateTime(2026, 12, 3),
      ),
      cardCount: 3,
      dueCount: due,
    );
  }

  final List<DeckEntry> entries = <DeckEntry>[
    entry('a', 'biology', description: 'Cells and genes', due: 2),
    entry('b', 'Algorithms', due: 5),
    entry('c', 'Office Japanese', description: 'Biology of speech', due: 0),
  ];

  List<String> ids(List<DeckEntry> items) =>
      items.map((DeckEntry item) => item.deck.id).toList();

  test('the default browser keeps the library order', () {
    expect(ids(browseDecks(entries, const DeckBrowser())), <String>[
      'a',
      'b',
      'c',
    ]);
  });

  test('search matches name or description, ignoring case and spaces', () {
    expect(
      ids(browseDecks(entries, const DeckBrowser(query: '  BIOLOGY '))),
      <String>['a', 'c'],
    );
    expect(
      ids(browseDecks(entries, const DeckBrowser(query: 'algo'))),
      <String>['b'],
    );
  });

  test('due today keeps only decks with a due card', () {
    expect(
      ids(browseDecks(entries, const DeckBrowser(filter: DeckFilter.due))),
      <String>['a', 'b'],
    );
    expect(
      ids(
        browseDecks(
          entries,
          const DeckBrowser(query: 'japanese', filter: DeckFilter.due),
        ),
      ),
      isEmpty,
    );
  });

  test('name sort ignores case and due sort puts the most due first', () {
    expect(
      ids(browseDecks(entries, const DeckBrowser(sort: DeckSort.name))),
      <String>['b', 'a', 'c'],
    );
    expect(
      ids(browseDecks(entries, const DeckBrowser(sort: DeckSort.dueFirst))),
      <String>['b', 'a', 'c'],
    );
  });

  test('ties keep the library order', () {
    final List<DeckEntry> tied = <DeckEntry>[
      entry('x', 'Same', due: 1),
      entry('y', 'same', due: 1),
      entry('z', 'SAME', due: 1),
    ];
    expect(
      ids(browseDecks(tied, const DeckBrowser(sort: DeckSort.dueFirst))),
      <String>['x', 'y', 'z'],
    );
    expect(
      ids(browseDecks(tied, const DeckBrowser(sort: DeckSort.name))),
      <String>['x', 'y', 'z'],
    );
  });

  test('browsing does not change the input list', () {
    final List<DeckEntry> copy = List<DeckEntry>.of(entries);
    browseDecks(copy, const DeckBrowser(sort: DeckSort.name, query: 'a'));
    expect(ids(copy), <String>['a', 'b', 'c']);
  });

  test('isNarrowed follows search and filter, not sort', () {
    expect(const DeckBrowser().isNarrowed, isFalse);
    expect(const DeckBrowser(query: '   ').isNarrowed, isFalse);
    expect(const DeckBrowser(sort: DeckSort.name).isNarrowed, isFalse);
    expect(const DeckBrowser(query: 'x').isNarrowed, isTrue);
    expect(const DeckBrowser(filter: DeckFilter.due).isNarrowed, isTrue);
  });
}
