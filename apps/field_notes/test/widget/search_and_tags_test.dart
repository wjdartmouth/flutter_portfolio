import 'dart:async';

import 'package:field_notes/features/journal/data/journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class _FailingRepository implements JournalRepository {
  @override
  Stream<List<Note>> watchNotes({
    NoteSort sort = NoteSort.updated,
    String? tagId,
  }) {
    return Stream<List<Note>>.error(StateError('disk'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingRepository implements JournalRepository {
  final StreamController<List<Note>> controller =
      StreamController<List<Note>>();

  @override
  Stream<List<Note>> watchNotes({
    NoteSort sort = NoteSort.updated,
    String? tagId,
  }) {
    return controller.stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('search-field')), text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search finds notes and highlights the matched words', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/search',
    );
    expect(find.text('Find a note'), findsOneWidget);

    await _search(tester, 'snippet');
    expect(find.text('1 result'), findsOneWidget);
    expect(find.byKey(const Key('search-result-count')), findsOneWidget);

    final bool highlighted = tester
        .widgetList<RichText>(find.byType(RichText))
        .any((RichText rich) {
          var found = false;
          rich.text.visitChildren((InlineSpan span) {
            if (span is TextSpan &&
                span.text?.toLowerCase() == 'snippet' &&
                span.style?.backgroundColor != null) {
              found = true;
            }
            return true;
          });
          return found;
        });
    expect(highlighted, isTrue);

    await _search(tester, 'zzz');
    expect(find.text('No matches'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear-search')));
    await tester.pumpAndSettle();
    expect(find.text('Find a note'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('search results open the note and survive typed operators', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/search',
    );

    await _search(tester, 'sqlite AND "');
    expect(find.text('2 results'), findsOneWidget);

    await tester.tap(find.text('Soft deletes and sync'));
    await tester.pumpAndSettle();
    expect(find.text('Edit note'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // The query is kept while the result is open.
    expect(find.text('2 results'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('a tag chip narrows search results', (WidgetTester tester) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/search',
    );

    await _search(tester, 'the');
    final String all = tester
        .widget<Text>(find.byKey(const Key('search-result-count')))
        .data!;

    await tester.tap(find.byKey(const Key('search-tag-Writing')));
    await tester.pumpAndSettle();
    expect(find.text('1 result'), findsOneWidget);
    expect(all, isNot('1 result'));

    await closeFieldNotes(tester, journal);
  });

  testWidgets('opening a tag filters notes to that tag', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/tags',
    );

    await tester.tap(find.text('Architecture'));
    await tester.pumpAndSettle();

    expect(find.text('2 notes'), findsOneWidget);
    expect(find.text('Offline-first, in one sentence'), findsOneWidget);
    expect(find.text('Soft deletes and sync'), findsOneWidget);
    expect(find.text('SQLite full-text search'), findsNothing);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Study method'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('a new note from a tag starts with that tag', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/tags',
    );
    await tester.ensureVisible(find.text('Writing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Writing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-note-in-tag')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('editor-tag-Writing')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('note-title')), 'Draft titles');
    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();

    expect(find.text('2 notes'), findsOneWidget);
    expect(find.text('Draft titles'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('renaming a tag to an existing name merges them', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/tags',
    );

    await tester.ensureVisible(find.byKey(const Key('tag-menu-Writing')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tag-menu-Writing')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('rename-tag-field')), '');
    await tester.tap(find.byKey(const Key('confirm-rename-tag')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a tag name.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('rename-tag-field')),
      'study method',
    );
    await tester.tap(find.byKey(const Key('confirm-rename-tag')));
    await tester.pumpAndSettle();

    expect(find.text('Writing'), findsNothing);
    final List<TagWithCount> tags = await journal.repository.watchTags().first;
    final TagWithCount study = tags.firstWhere(
      (TagWithCount t) => t.tag.name == 'Study method',
    );
    expect(study.noteCount, 2);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('deleting a tag asks first and keeps the notes', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/tags',
    );

    await tester.tap(find.byKey(const Key('tag-menu-Japanese')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete "Japanese"?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Japanese'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tag-menu-Japanese')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-tag')));
    await tester.pumpAndSettle();

    expect(find.text('Japanese'), findsNothing);
    final List<Note> notes = await journal.repository.watchNotes().first;
    expect(notes, hasLength(6));
    final Note keigo = notes.firstWhere(
      (Note note) => note.title.startsWith('敬語'),
    );
    expect(keigo.tags.map((Tag t) => t.name), <String>['Business']);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('an empty tag list explains how to add tags', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/tags',
    );
    expect(find.text('No tags yet'), findsOneWidget);
    await closeFieldNotes(tester, journal);
  });

  testWidgets('settings changes the theme and shows storage counts', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      seeded: true,
      initialLocation: '/settings',
    );

    expect(find.text('6'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.byKey(const Key('open-recently-deleted')), findsOneWidget);
    expect(find.text('Trash is empty'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(await journal.themePreferences.load(), ThemeMode.dark);
    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.themeMode, ThemeMode.dark);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('the journal shows loading, then data', (
    WidgetTester tester,
  ) async {
    final _PendingRepository repository = _PendingRepository();
    final TestJournal journal = await pumpFieldNotes(
      tester,
      repository: repository,
      settle: false,
    );
    expect(find.text('Opening your journal'), findsOneWidget);

    // The saved sort loads first; the journal stream is still pending.
    await tester.pump();
    await tester.pump();
    expect(find.text('Opening your journal'), findsOneWidget);

    repository.controller.add(<Note>[]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Your journal is empty'), findsOneWidget);

    await repository.controller.close();
    await closeFieldNotes(tester, journal);
  });

  testWidgets('the journal shows an error with Try again', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      repository: _FailingRepository(),
    );
    expect(find.text('Could not open your journal.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await closeFieldNotes(tester, journal);
  });
}
