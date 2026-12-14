import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/deck.dart';
import 'package:recall/features/library/domain/flashcard.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/library/domain/schedule.dart';

import '../helpers.dart';

void main() {
  Deck deck(String id, String name, {String description = '', int day = 0}) {
    return Deck(
      id: id,
      name: name,
      description: description,
      createdAt: testNow.add(Duration(days: day)),
    );
  }

  Flashcard card(String id, String deckId, {bool due = true}) {
    return Flashcard(
      id: id,
      deckId: deckId,
      front: 'Front $id',
      back: 'Back $id',
      createdAt: testNow,
      schedule: Schedule.fresh(
        due ? testNow : testNow.add(const Duration(days: 5)),
      ),
    );
  }

  final LibrarySnapshot library = LibrarySnapshot(
    decks: <Deck>[
      deck('deck_bio', 'Biology', description: 'Cells and genes'),
      deck('deck_algo', 'Algorithms', day: 1),
      deck('deck_jp', 'Office Japanese', description: 'Email phrases', day: 2),
    ],
    cards: <Flashcard>[
      card('b1', 'deck_bio'),
      card('a1', 'deck_algo'),
      card('a2', 'deck_algo'),
      card('j1', 'deck_jp', due: false),
    ],
  );

  List<String> shownOrder(WidgetTester tester, List<String> names) {
    final List<String> present = <String>[
      for (final String name in names)
        if (tester.any(find.text(name))) name,
    ];
    present.sort((String a, String b) {
      return tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy);
    });
    return present;
  }

  const List<String> names = <String>[
    'Biology',
    'Algorithms',
    'Office Japanese',
  ];

  testWidgets('search narrows decks by name or description', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);

    await tester.enterText(find.byKey(const Key('deck-search')), 'genes');
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Algorithms'), findsNothing);
    expect(find.text('Office Japanese'), findsNothing);

    await tester.enterText(find.byKey(const Key('deck-search')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching decks'), findsOneWidget);
    expect(find.text('No decks yet'), findsNothing);

    await tester.tap(find.text('Show all decks'));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Algorithms'), findsOneWidget);
    expect(find.text('Office Japanese'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('deck-search')))
          .controller!
          .text,
      '',
    );
  });

  testWidgets('due today hides decks with nothing due', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);

    await tester.tap(find.byKey(const Key('deck-filter-due')));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Algorithms'), findsOneWidget);
    expect(find.text('Office Japanese'), findsNothing);
  });

  testWidgets('sort by name and by most due first reorder the list', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);
    expect(shownOrder(tester, names), names);

    await tester.tap(find.byKey(const Key('deck-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deck-sort-name')));
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), <String>[
      'Algorithms',
      'Biology',
      'Office Japanese',
    ]);
  });

  testWidgets('search, filter, and sort survive opening a deck and Stats', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, library: library);

    await tester.enterText(find.byKey(const Key('deck-search')), 'o');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deck-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deck-sort-name')));
    await tester.pumpAndSettle();
    final List<String> before = shownOrder(tester, names);
    expect(before.first, 'Algorithms');

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    expect(find.text('Cells and genes'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(find.byKey(const Key('deck-search')))
          .controller!
          .text,
      'o',
    );
    expect(shownOrder(tester, names), before);

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NavigationDestination).first);
    await tester.pumpAndSettle();
    expect(shownOrder(tester, names), before);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('deck-filter-all')))
          .selected,
      isTrue,
    );
  });

  testWidgets(
    'swiping a deck deletes it with its cards, and undo restores it',
    (WidgetTester tester) async {
      final InMemoryLibraryRepository repository = InMemoryLibraryRepository(
        library,
      );
      await pumpRecall(tester, repository: repository);

      await tester.drag(find.text('Algorithms'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(find.text('Algorithms'), findsNothing);
      expect(find.text('Delete this deck?'), findsNothing);
      expect(find.text('Algorithms deleted.'), findsOneWidget);
      LibrarySnapshot saved = await repository.load();
      expect(saved.decks.map((Deck d) => d.id), <String>[
        'deck_bio',
        'deck_jp',
      ]);
      expect(saved.cards.map((Flashcard c) => c.id), <String>['b1', 'j1']);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.text('Algorithms'), findsOneWidget);
      expect(shownOrder(tester, names), names);
      saved = await repository.load();
      expect(saved.decks.map((Deck d) => d.id), <String>[
        'deck_bio',
        'deck_algo',
        'deck_jp',
      ]);
      expect(saved.cards, hasLength(4));
    },
  );

  testWidgets('swiping away the last deck shows the empty state', (
    WidgetTester tester,
  ) async {
    await pumpRecall(
      tester,
      library: LibrarySnapshot(decks: <Deck>[deck('deck_bio', 'Biology')]),
    );
    await tester.drag(find.text('Biology'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('No decks yet'), findsOneWidget);
    expect(find.byKey(const Key('deck-search')), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Biology'), findsOneWidget);
  });
}
