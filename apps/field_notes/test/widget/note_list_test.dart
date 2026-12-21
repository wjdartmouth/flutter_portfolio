import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

void main() {
  testWidgets('an empty journal shows the empty state and opens the editor', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);

    expect(find.text('Your journal is empty'), findsOneWidget);
    expect(find.byKey(const Key('new-note')), findsNothing);

    await tester.tap(find.byKey(const Key('empty-new-note')));
    await tester.pumpAndSettle();
    expect(find.text('New note'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('the seeded journal lists notes with pinned first', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    expect(find.text('6 notes on this device.'), findsOneWidget);
    final double pinnedY = tester
        .getTopLeft(find.text('How I take notes for a new topic'))
        .dy;
    final double otherY = tester
        .getTopLeft(find.text('SQLite full-text search'))
        .dy;
    expect(pinnedY, lessThan(otherY));
    expect(find.text('Study method'), findsWidgets);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('swiping a note deletes it and Undo brings it back', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final List<Note> before = await journal.repository.watchNotes().first;
    final Note target = before.firstWhere(
      (Note note) => note.title == 'Offline-first, in one sentence',
    );

    await tester.drag(
      find.byKey(ValueKey<String>('dismiss-note-${target.id}')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Offline-first, in one sentence'), findsNothing);
    expect(find.text('Note deleted.'), findsOneWidget);
    expect(find.text('5 notes on this device.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Offline-first, in one sentence'), findsOneWidget);
    expect(find.text('6 notes on this device.'), findsOneWidget);
    final Note? restored = await journal.repository.findNote(target.id);
    expect(restored, isNotNull);
    expect(restored!.tags.map((Tag t) => t.name), <String>['Architecture']);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('sorting by title reorders the list', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.byKey(const Key('sort-notes')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title').last);
    await tester.pumpAndSettle();

    final double howY = tester
        .getTopLeft(find.text('How I take notes for a new topic'))
        .dy;
    final double offlineY = tester
        .getTopLeft(find.text('Offline-first, in one sentence'))
        .dy;
    // Pinned stays first even when sorting by title.
    expect(howY, lessThan(offlineY));
    final List<Note> ordered = await journal.repository
        .watchNotes(sort: NoteSort.title)
        .first;
    expect(ordered.map((Note note) => note.title).toList(), <String>[
      'How I take notes for a new topic',
      'Offline-first, in one sentence',
      'Soft deletes and sync',
      'Spaced repetition and journaling',
      'SQLite full-text search',
      '敬語: 尊敬語と謙譲語',
    ]);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('the chosen sort order is kept across a restart', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.byKey(const Key('sort-notes')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Title').last);
    await tester.pumpAndSettle();
    expect(await journal.sortPreferences.load(), NoteSort.title);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));

    await pumpFieldNotes(
      tester,
      journal: journal,
      sortPreferences: journal.sortPreferences,
    );

    await tester.tap(find.byKey(const Key('sort-notes')));
    await tester.pumpAndSettle();
    expect(find.text('Title  ✓'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('deleting every note shows the empty state again', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    await journal.repository.createNote(const NoteDraft(title: 'Only note'));
    await tester.pumpAndSettle();
    expect(find.text('Only note'), findsOneWidget);

    final List<Note> notes = await journal.repository.watchNotes().first;
    await tester.drag(
      find.byKey(ValueKey<String>('dismiss-note-${notes.single.id}')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your journal is empty'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });
}
