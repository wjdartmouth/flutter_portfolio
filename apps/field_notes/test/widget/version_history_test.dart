import 'dart:async';

import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class _FailingVersionsRepository implements JournalRepository {
  _FailingVersionsRepository(this._inner);

  final JournalRepository _inner;

  @override
  Stream<List<NoteVersion>> watchNoteVersions(String noteId) =>
      Stream<List<NoteVersion>>.error(StateError('disk'));

  @override
  Stream<Note?> watchNote(String id) => _inner.watchNote(id);

  @override
  Future<Note?> findNote(String id) => _inner.findNote(id);

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingVersionsRepository implements JournalRepository {
  _PendingVersionsRepository(this._inner);

  final JournalRepository _inner;
  final StreamController<List<NoteVersion>> controller =
      StreamController<List<NoteVersion>>();

  @override
  Stream<List<NoteVersion>> watchNoteVersions(String noteId) =>
      controller.stream;

  @override
  Stream<Note?> watchNote(String id) => _inner.watchNote(id);

  @override
  int get schemaVersion => _inner.schemaVersion;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stored versions of [noteId], newest first, read with a one-shot query.
///
/// Awaiting `watchNoteVersions(...).first` directly inside a widget test
/// leaves Drift's stream cleanup waiting on the test's fake clock, and the
/// test never finishes, so widget tests read the table instead.
Future<List<NoteVersionRow>> versionRows(
  TestJournal journal,
  String noteId,
) async {
  final List<NoteVersionRow> rows = await (journal.database.select(
    journal.database.noteVersions,
  )..where(($NoteVersionsTable v) => v.noteId.equals(noteId))).get();
  final List<NoteVersionRow> sorted = List<NoteVersionRow>.of(rows);
  // Insertion order breaks ties, and later rows were inserted later.
  final Map<String, int> order = <String, int>{
    for (var i = 0; i < rows.length; i++) rows[i].id: i,
  };
  sorted.sort((NoteVersionRow a, NoteVersionRow b) {
    final int byTime = b.savedAt.compareTo(a.savedAt);
    return byTime != 0 ? byTime : order[b.id]!.compareTo(order[a.id]!);
  });
  return sorted;
}

Future<List<String>> versionTitles(TestJournal journal, String noteId) async {
  final List<NoteVersionRow> rows = await versionRows(journal, noteId);
  return <String>[for (final NoteVersionRow row in rows) row.title];
}

Future<String> _noteWithHistory(TestJournal journal) async {
  final JournalRepository repo = journal.repository;
  final String id = await repo.createNote(
    const NoteDraft(
      title: 'First draft of the idea',
      body: 'Spaced repetition works best daily.\nSecond line.',
      tagNames: <String>['Study'],
    ),
  );
  await repo.updateNote(
    id,
    const NoteDraft(
      title: 'Second draft of the idea',
      body: 'Review a little every day.',
      tagNames: <String>['Study', 'Memory'],
      pinned: true,
    ),
  );
  return id;
}

String _titleText(WidgetTester tester) {
  return tester
      .widget<TextField>(find.byKey(const Key('note-title')))
      .controller!
      .text;
}

void main() {
  testWidgets('a new note has no Version history action', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/notes/new',
    );
    expect(find.text('New note'), findsOneWidget);
    expect(find.byKey(const Key('version-history')), findsNothing);
    await closeFieldNotes(tester, journal);
  });

  testWidgets(
    'version history opens from the editor and shows the empty state',
    (WidgetTester tester) async {
      final TestJournal journal = await pumpFieldNotes(tester);
      final String id = await journal.repository.createNote(
        const NoteDraft(title: 'Never changed'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Never changed'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('version-history')), findsOneWidget);
      expect(find.byTooltip('Version history'), findsOneWidget);
      await tester.tap(find.byKey(const Key('version-history')));
      await tester.pumpAndSettle();

      expect(find.text('Version history'), findsOneWidget);
      expect(find.text('No earlier versions yet.'), findsOneWidget);
      expect(
        find.text('A version is saved when you change a note.'),
        findsOneWidget,
      );

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Edit note'), findsOneWidget);
      expect(await versionTitles(journal, id), isEmpty);

      await closeFieldNotes(tester, journal);
    },
  );

  testWidgets('lists versions newest first and opens one in full', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    final String id = await _noteWithHistory(journal);
    await journal.repository.updateNote(
      id,
      const NoteDraft(
        title: 'Third draft of the idea',
        body: 'Review a little every day.',
        tagNames: <String>['Study', 'Memory'],
        pinned: true,
      ),
    );
    final List<NoteVersionRow> versions = await versionRows(journal, id);
    expect(versions, hasLength(2));

    await tester.pumpAndSettle();
    await tester.tap(find.text('Third draft of the idea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('version-history')));
    await tester.pumpAndSettle();
    expect(find.text('Version history'), findsOneWidget);
    expect(find.text('First draft of the idea'), findsOneWidget);
    expect(find.text('Second draft of the idea'), findsOneWidget);
    expect(find.text('Spaced repetition works best daily.'), findsOneWidget);
    expect(find.text('Review a little every day.'), findsOneWidget);
    expect(find.textContaining('Saved '), findsNWidgets(2));

    final double secondY = tester
        .getTopLeft(find.text('Second draft of the idea'))
        .dy;
    final double firstY = tester
        .getTopLeft(find.text('First draft of the idea'))
        .dy;
    expect(secondY, lessThan(firstY));

    await tester.tap(find.byKey(Key('note-version-${versions.last.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Earlier version'), findsOneWidget);
    expect(find.byKey(const Key('version-title')), findsOneWidget);
    expect(find.text('First draft of the idea'), findsOneWidget);
    expect(
      find.text('Spaced repetition works best daily.\nSecond line.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('version-tag-Study')), findsOneWidget);
    expect(find.text('Not pinned'), findsOneWidget);
    expect(find.text('Restore this version'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('restoring a version asks first, then returns to the editor', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    final String id = await _noteWithHistory(journal);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second draft of the idea'));
    await tester.pumpAndSettle();
    expect(_titleText(tester), 'Second draft of the idea');

    await tester.tap(find.byKey(const Key('version-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First draft of the idea'));
    await tester.pumpAndSettle();
    expect(find.text('Earlier version'), findsOneWidget);

    await tester.tap(find.byKey(const Key('restore-version')));
    await tester.pumpAndSettle();
    expect(find.text('Restore this version?'), findsOneWidget);
    expect(
      find.text('The current note is kept in version history.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('confirm-restore-version')));
    await tester.pumpAndSettle();

    expect(find.text('Edit note'), findsOneWidget);
    expect(find.text('Version restored.'), findsOneWidget);
    expect(_titleText(tester), 'First draft of the idea');
    expect(
      find.text('Spaced repetition works best daily.\nSecond line.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('editor-tag-Study')), findsOneWidget);
    expect(find.byKey(const Key('editor-tag-Memory')), findsNothing);

    final Note note = (await journal.repository.findNote(id))!;
    expect(note.title, 'First draft of the idea');
    expect(note.pinned, isFalse);
    final List<String> versions = await versionTitles(journal, id);
    expect(versions, hasLength(2));
    expect(versions.first, 'Second draft of the idea');

    // Leaving the editor does not ask about unsaved changes.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);

    await closeFieldNotes(tester, journal);
  });

  testWidgets(
    'saving before history keeps unsaved writing recoverable after restore',
    (WidgetTester tester) async {
      final TestJournal journal = await pumpFieldNotes(tester);
      final String id = await _noteWithHistory(journal);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second draft of the idea'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-body')), 'New writing');
      await tester.pump(const Duration(milliseconds: 700));
      expect((await journal.repository.loadDraft(id))?.body, 'New writing');

      await tester.tap(find.byKey(const Key('version-history')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save-before-history')));
      await tester.pumpAndSettle();
      expect((await journal.repository.findNote(id))?.body, 'New writing');
      expect(await journal.repository.loadDraft(id), isNull);

      await tester.tap(find.text('First draft of the idea'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('restore-version')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-restore-version')));
      await tester.pumpAndSettle();

      expect(_titleText(tester), 'First draft of the idea');
      expect((await versionRows(journal, id)).first.body, 'New writing');
      // The still-open editor must keep saving drafts against the new revision.
      await tester.enterText(
        find.byKey(const Key('note-body')),
        'More writing',
      );
      await tester.pump(const Duration(milliseconds: 700));
      final Note restored = (await journal.repository.findNote(id))!;
      expect(
        (await journal.repository.loadDraft(id))?.baseRevision,
        restored.revision,
      );
      await closeFieldNotes(tester, journal);
    },
  );

  testWidgets(
    'cancel keeps edits and discard clears the draft without saving',
    (WidgetTester tester) async {
      final TestJournal journal = await pumpFieldNotes(tester);
      final String id = await _noteWithHistory(journal);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second draft of the idea'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('note-title')), 'Unfinished');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.tap(find.byKey(const Key('version-history')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_titleText(tester), 'Unfinished');
      expect((await journal.repository.loadDraft(id))?.title, 'Unfinished');

      await tester.tap(find.byKey(const Key('version-history')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Version history'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_titleText(tester), 'Second draft of the idea');
      expect(await journal.repository.loadDraft(id), isNull);
      expect(await versionTitles(journal, id), <String>[
        'First draft of the idea',
      ]);
      await closeFieldNotes(tester, journal);
    },
  );

  testWidgets('invalid edits block saving before history', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    final String id = await _noteWithHistory(journal);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second draft of the idea'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note-title')), '');
    await tester.tap(find.byKey(const Key('version-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-before-history')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a title.'), findsOneWidget);
    expect(_titleText(tester), isEmpty);
    expect(
      (await journal.repository.findNote(id))?.title,
      'Second draft of the idea',
    );
    await closeFieldNotes(tester, journal);
  });

  testWidgets('cancelling the restore confirmation leaves the note unchanged', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    final String id = await _noteWithHistory(journal);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Second draft of the idea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('version-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First draft of the idea'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('restore-version')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Earlier version'), findsOneWidget);
    expect(find.text('Version restored.'), findsNothing);
    final Note note = (await journal.repository.findNote(id))!;
    expect(note.title, 'Second draft of the idea');
    expect(note.pinned, isTrue);
    expect(note.revision, 2);
    expect(await versionTitles(journal, id), hasLength(1));

    await closeFieldNotes(tester, journal);
  });

  testWidgets('version history shows loading, then an error with Try again', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await TestJournal.create();
    final String id = await journal.repository.createNote(
      const NoteDraft(title: 'Loading note'),
    );
    final _PendingVersionsRepository pending = _PendingVersionsRepository(
      journal.repository,
    );
    await pumpFieldNotes(
      tester,
      journal: journal,
      repository: pending,
      initialLocation: '/notes/$id/history',
      settle: false,
    );
    await tester.pump();
    expect(find.text('Opening version history'), findsOneWidget);
    pending.controller.add(const <NoteVersion>[]);
    await tester.pumpAndSettle();
    expect(find.text('No earlier versions yet.'), findsOneWidget);
    await closeFieldNotes(tester, journal);

    final TestJournal failing = await TestJournal.create();
    final String failingId = await failing.repository.createNote(
      const NoteDraft(title: 'Failing note'),
    );
    await pumpFieldNotes(
      tester,
      journal: failing,
      repository: _FailingVersionsRepository(failing.repository),
      initialLocation: '/notes/$failingId/history',
    );
    expect(find.text('Could not open version history.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await closeFieldNotes(tester, failing);
  });
}
