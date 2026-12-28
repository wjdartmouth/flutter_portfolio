import 'package:field_notes/features/journal/domain/note.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Future<void> _addTag(WidgetTester tester, String name) async {
  await tester.enterText(find.byKey(const Key('tag-input')), name);
  await tester.tap(find.byKey(const Key('add-tag')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('creating a note validates the title, then saves with tags', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);

    await tester.tap(find.byKey(const Key('empty-new-note')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pump();
    expect(find.text('Enter a title.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('note-title')),
      'Widget tests and Drift',
    );
    await tester.pump();
    expect(find.text('Enter a title.'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('note-body')),
      'Use an in-memory database so each test starts clean.',
    );
    await _addTag(tester, 'Flutter');
    await _addTag(tester, '#Testing');
    expect(find.byKey(const Key('editor-tag-Flutter')), findsOneWidget);
    expect(find.byKey(const Key('editor-tag-Testing')), findsOneWidget);

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();

    expect(find.text('Journal'), findsOneWidget);
    expect(find.text('Widget tests and Drift'), findsOneWidget);
    final List<Note> notes = await journal.repository.watchNotes().first;
    expect(notes, hasLength(1));
    expect(notes.single.body, contains('in-memory database'));
    expect(notes.single.tags.map((Tag t) => t.name), <String>[
      'Flutter',
      'Testing',
    ]);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('editing a note saves the new title and removes a tag', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    expect(find.text('Edit note'), findsOneWidget);
    expect(find.byKey(const Key('editor-tag-SQLite')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('note-title')),
      'SQLite FTS5 notes',
    );
    final InputChip chip = tester.widget<InputChip>(
      find.byKey(const Key('editor-tag-Flutter')),
    );
    chip.onDeleted!();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-tag-Flutter')), findsNothing);

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();

    expect(find.text('SQLite FTS5 notes'), findsOneWidget);
    expect(find.text('SQLite full-text search'), findsNothing);
    final List<Note> notes = await journal.repository.watchNotes().first;
    final Note edited = notes.firstWhere(
      (Note note) => note.title == 'SQLite FTS5 notes',
    );
    expect(edited.tags.map((Tag t) => t.name), <String>['SQLite']);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('leaving an edited note asks before discarding changes', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note-title')), 'Changed');
    await tester.pump();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('keep-editing')));
    await tester.pumpAndSettle();
    expect(find.text('Edit note'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('discard-changes')));
    await tester.pumpAndSettle();
    expect(find.text('Journal'), findsOneWidget);
    expect(find.text('SQLite full-text search'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('leaving an unchanged note does not ask', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Journal'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('deleting from the editor confirms, then offers Undo', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete-note')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this note?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Edit note'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-note')));
    await tester.pumpAndSettle();

    expect(find.text('Journal'), findsOneWidget);
    expect(find.text('SQLite full-text search'), findsNothing);
    expect(find.text('Note deleted.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('SQLite full-text search'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('pinning a note in the editor moves it to the top', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);

    await tester.scrollUntilVisible(
      find.text('Soft deletes and sync'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Soft deletes and sync'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('toggle-pin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();

    final List<Note> notes = await journal.repository.watchNotes().first;
    expect(notes.first.title, 'How I take notes for a new topic');
    expect(notes[1].title, 'Soft deletes and sync');
    expect(notes[1].pinned, isTrue);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('copy as Markdown puts the note on the clipboard', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('copy-as-markdown')), findsOneWidget);

    await tester.tap(find.byKey(const Key('copy-as-markdown')));
    await tester.pumpAndSettle();

    expect(find.text('Copied as Markdown'), findsOneWidget);
    expect(clipboard, contains('# SQLite full-text search'));
    expect(clipboard, contains('Tags: Flutter, SQLite'));
    expect(clipboard, contains('FTS5 keeps an inverted index of words.'));

    await closeFieldNotes(tester, journal);
  });

  testWidgets('a link to a missing note shows not found', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/notes/does-not-exist',
    );

    expect(find.text('Note not found'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });
}
