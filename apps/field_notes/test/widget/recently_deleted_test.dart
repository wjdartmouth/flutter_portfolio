import 'dart:async';

import 'package:field_notes/features/journal/data/journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class _FailingDeletedRepository implements JournalRepository {
  @override
  Stream<List<Note>> watchDeletedNotes() {
    return Stream<List<Note>>.error(StateError('disk'));
  }

  @override
  Stream<JournalStats> watchStats() {
    return Stream<JournalStats>.value(
      const JournalStats(noteCount: 0, tagCount: 0, deletedNoteCount: 0),
    );
  }

  @override
  int get schemaVersion => 4;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingDeletedRepository implements JournalRepository {
  final StreamController<List<Note>> controller =
      StreamController<List<Note>>();

  @override
  Stream<List<Note>> watchDeletedNotes() => controller.stream;

  @override
  Stream<JournalStats> watchStats() {
    return Stream<JournalStats>.value(
      const JournalStats(noteCount: 0, tagCount: 0, deletedNoteCount: 0),
    );
  }

  @override
  int get schemaVersion => 4;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('settings opens Recently Deleted and restores a note', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings',
    );
    final String id = await journal.repository.createNote(
      const NoteDraft(title: 'Undo later', body: 'Keep this.'),
    );
    await journal.repository.deleteNote(id);
    await tester.pumpAndSettle();

    expect(find.text('1'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const Key('open-recently-deleted')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('open-recently-deleted')));
    await tester.pumpAndSettle();

    expect(find.text('Recently Deleted'), findsOneWidget);
    expect(find.text('Undo later'), findsOneWidget);
    expect(find.textContaining('Deleted'), findsWidgets);

    await tester.tap(find.byKey(Key('restore-note-$id')));
    await tester.pumpAndSettle();

    expect(find.text('Note restored.'), findsOneWidget);
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(await journal.repository.findNote(id), isNotNull);
    expect(
      (await journal.repository.watchSearch('Undo').first).map(
        (hit) => hit.note.title,
      ),
      <String>['Undo later'],
    );

    await closeFieldNotes(tester, journal);
  });

  testWidgets('permanent delete asks first and then removes the note', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/trash',
    );
    final String id = await journal.repository.createNote(
      const NoteDraft(title: 'Gone for good'),
    );
    await journal.repository.deleteNote(id);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(Key('purge-note-$id')));
    await tester.pumpAndSettle();
    expect(find.text('Delete forever?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Gone for good'), findsOneWidget);

    await tester.tap(find.byKey(Key('purge-note-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-purge-note')));
    await tester.pumpAndSettle();

    expect(find.text('Note deleted forever.'), findsOneWidget);
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(await journal.repository.watchDeletedNotes().first, isEmpty);
    final rows = await journal.database
        .customSelect('SELECT count(*) AS c FROM notes')
        .getSingle();
    expect(rows.read<int>('c'), 0);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('Empty trash asks first and then clears every tombstone', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/trash',
    );
    final String keep = await journal.repository.createNote(
      const NoteDraft(title: 'Still here'),
    );
    final String a = await journal.repository.createNote(
      const NoteDraft(title: 'Trash A'),
    );
    final String b = await journal.repository.createNote(
      const NoteDraft(title: 'Trash B'),
    );
    await journal.repository.deleteNote(a);
    await journal.repository.deleteNote(b);
    await tester.pumpAndSettle();

    expect(find.text('Trash A'), findsOneWidget);
    expect(find.text('Trash B'), findsOneWidget);

    await tester.tap(find.byKey(const Key('empty-trash')));
    await tester.pumpAndSettle();
    expect(find.text('Empty trash?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Trash A'), findsOneWidget);

    await tester.tap(find.byKey(const Key('empty-trash')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-empty-trash')));
    await tester.pumpAndSettle();

    expect(find.text('Trash emptied.'), findsOneWidget);
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(await journal.repository.findNote(keep), isNotNull);
    expect(await journal.repository.watchDeletedNotes().first, isEmpty);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('Recently Deleted shows the empty state', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/trash',
    );
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(find.byKey(const Key('empty-trash')), findsNothing);
    await closeFieldNotes(tester, journal);
  });

  testWidgets('Recently Deleted shows loading, then data', (
    WidgetTester tester,
  ) async {
    final _PendingDeletedRepository repository = _PendingDeletedRepository();
    final TestJournal journal = await pumpFieldNotes(
      tester,
      repository: repository,
      initialLocation: '/settings/trash',
      settle: false,
    );
    expect(find.text('Opening Recently Deleted'), findsOneWidget);

    repository.controller.add(<Note>[]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Trash is empty'), findsOneWidget);

    await repository.controller.close();
    await closeFieldNotes(tester, journal);
  });

  testWidgets('Recently Deleted shows an error with Try again', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      repository: _FailingDeletedRepository(),
      initialLocation: '/settings/trash',
    );
    expect(find.text('Could not open Recently Deleted.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await closeFieldNotes(tester, journal);
  });
}
