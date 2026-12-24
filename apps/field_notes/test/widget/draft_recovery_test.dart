import 'package:field_notes/features/journal/domain/editor_draft.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

const Duration _afterDebounce = Duration(milliseconds: 700);

String _fieldText(WidgetTester tester, Key key) {
  return tester.widget<TextField>(find.byKey(key)).controller!.text;
}

Future<String> _openSeededNote(WidgetTester tester, TestJournal journal) async {
  await tester.tap(find.text('SQLite full-text search'));
  await tester.pumpAndSettle();
  final List<Note> notes = await journal.repository.watchNotes().first;
  return notes.firstWhere((Note n) => n.title == 'SQLite full-text search').id;
}

/// Simulates the app being killed: the widget tree goes away without the
/// editor getting a chance to save.
Future<void> _killApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets('typing saves a draft after a pause, and reopening offers it', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final String id = await _openSeededNote(tester, journal);

    await tester.enterText(
      find.byKey(const Key('note-body')),
      'Written before the app was killed.',
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(await journal.repository.loadDraft(id), null);

    await tester.pump(_afterDebounce);
    final EditorDraft? draft = await journal.repository.loadDraft(id);
    expect(draft, isNot(null));
    expect(draft!.body, 'Written before the app was killed.');
    expect(draft.baseRevision, 1);

    await _killApp(tester);
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/notes/$id',
    );

    expect(find.text('Restore unsaved draft?'), findsOneWidget);
    expect(
      _fieldText(tester, const Key('note-body')),
      isNot('Written before the app was killed.'),
    );

    await tester.tap(find.byKey(const Key('restore-draft')));
    await tester.pumpAndSettle();
    expect(find.text('Restore unsaved draft?'), findsNothing);
    expect(
      _fieldText(tester, const Key('note-body')),
      'Written before the app was killed.',
    );

    // The restored draft is unsaved, so leaving still asks. The editor was
    // opened as the first route, so use the system back gesture.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('keep-editing')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();
    final Note saved = (await journal.repository.findNote(id))!;
    expect(saved.body, 'Written before the app was killed.');
    expect(await journal.repository.loadDraft(id), null);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('discarding the offered draft keeps the saved note', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final String id = await _openSeededNote(tester, journal);
    final Note before = (await journal.repository.findNote(id))!;
    await journal.repository.saveDraft(
      EditorDraft(
        key: id,
        title: 'Draft title',
        body: 'Draft body',
        tagNames: <String>['Draft tag'],
        pinned: !before.pinned,
        updatedAt: testNow,
        baseRevision: before.revision,
      ),
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SQLite full-text search'));
    await tester.pumpAndSettle();
    expect(find.text('Restore unsaved draft?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('discard-draft')));
    await tester.pumpAndSettle();
    expect(find.text('Restore unsaved draft?'), findsNothing);
    expect(_fieldText(tester, const Key('note-title')), before.title);
    expect(_fieldText(tester, const Key('note-body')), before.body);
    expect(find.byKey(const Key('editor-tag-Draft tag')), findsNothing);
    expect(await journal.repository.loadDraft(id), null);

    // Nothing changed, so leaving does not ask.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('Notes').evaluate().isNotEmpty, isTrue);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('restoring a draft brings back title, tags, and pin', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await TestJournal.create(seeded: true);
    final List<Note> notes = await journal.repository.watchNotes().first;
    final Note note = notes.firstWhere(
      (Note n) => n.title == 'SQLite full-text search',
    );
    await journal.repository.saveDraft(
      EditorDraft(
        key: note.id,
        title: 'Recovered title',
        body: note.body,
        tagNames: <String>['Recovered'],
        pinned: !note.pinned,
        updatedAt: testNow,
        baseRevision: note.revision,
      ),
    );
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/notes/${note.id}',
    );
    expect(find.text('Restore unsaved draft?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restore-draft')));
    await tester.pumpAndSettle();

    expect(_fieldText(tester, const Key('note-title')), 'Recovered title');
    expect(find.byKey(const Key('editor-tag-Recovered')), findsOneWidget);
    expect(find.byKey(const Key('editor-tag-SQLite')), findsNothing);
    final IconButton pin = tester.widget<IconButton>(
      find.byKey(const Key('toggle-pin')),
    );
    expect(pin.isSelected, !note.pinned);

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();
    final Note saved = (await journal.repository.findNote(note.id))!;
    expect(saved.title, 'Recovered title');
    expect(saved.pinned, !note.pinned);
    expect(saved.tags.map((Tag t) => t.name), <String>['Recovered']);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('a draft for a new note is offered on the new-note screen', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester);
    await tester.tap(find.byKey(const Key('empty-new-note')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('note-title')),
      'Started earlier',
    );
    await tester.enterText(find.byKey(const Key('tag-input')), 'Inbox');
    await tester.pump(_afterDebounce);
    final EditorDraft? draft = await journal.repository.loadDraft('new');
    expect(draft, isNot(null));
    expect(draft!.title, 'Started earlier');
    // Text still in the tag field counts as part of the draft.
    expect(draft.tagNames, <String>['Inbox']);

    await _killApp(tester);
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/notes/new',
    );
    expect(find.text('Restore unsaved draft?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('restore-draft')));
    await tester.pumpAndSettle();
    expect(_fieldText(tester, const Key('note-title')), 'Started earlier');
    expect(find.byKey(const Key('editor-tag-Inbox')), findsOneWidget);

    await tester.tap(find.byKey(const Key('save-note')));
    await tester.pumpAndSettle();
    expect(await journal.repository.loadDraft('new'), null);
    expect(
      (await journal.repository.watchNotes().first).single.title,
      'Started earlier',
    );

    await closeFieldNotes(tester, journal);
  });

  testWidgets('new notes started from different tags keep separate drafts', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await TestJournal.create();
    await journal.repository.saveDraft(
      EditorDraft(
        key: 'new',
        title: 'Plain new note draft',
        body: '',
        tagNames: const <String>[],
        pinned: false,
        updatedAt: testNow,
      ),
    );
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/notes/new?tag=tag_other',
    );
    expect(find.text('Restore unsaved draft?'), findsNothing);
    await closeFieldNotes(tester, journal);
  });

  testWidgets(
    'discarding changes in the unsaved-changes guard clears the draft',
    (WidgetTester tester) async {
      final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
      final String id = await _openSeededNote(tester, journal);

      await tester.enterText(find.byKey(const Key('note-title')), 'Changed');
      await tester.pump(_afterDebounce);
      expect(await journal.repository.loadDraft(id), isNot(null));

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('keep-editing')));
      await tester.pumpAndSettle();
      expect(await journal.repository.loadDraft(id), isNot(null));

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('discard-changes')));
      await tester.pumpAndSettle();
      expect(find.text('SQLite full-text search'), findsOneWidget);
      expect(await journal.repository.loadDraft(id), null);

      await tester.tap(find.text('SQLite full-text search'));
      await tester.pumpAndSettle();
      expect(find.text('Restore unsaved draft?'), findsNothing);

      await closeFieldNotes(tester, journal);
    },
  );

  testWidgets('deleting the note clears its draft', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final String id = await _openSeededNote(tester, journal);
    await tester.enterText(find.byKey(const Key('note-title')), 'Changed');
    await tester.pump(_afterDebounce);
    expect(await journal.repository.loadDraft(id), isNot(null));

    await tester.tap(find.byKey(const Key('delete-note')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-note')));
    await tester.pumpAndSettle();
    expect(await journal.repository.loadDraft(id), null);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('unchanged content and edits typed back do not leave a draft', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final String id = await _openSeededNote(tester, journal);

    await tester.pump(_afterDebounce);
    expect(await journal.repository.loadDraft(id), null);

    await tester.enterText(find.byKey(const Key('note-title')), 'Changed');
    await tester.pump(_afterDebounce);
    expect(await journal.repository.loadDraft(id), isNot(null));

    await tester.enterText(
      find.byKey(const Key('note-title')),
      'SQLite full-text search',
    );
    await tester.pump(_afterDebounce);
    expect(await journal.repository.loadDraft(id), null);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('pausing the app writes the draft before the debounce', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(tester, seeded: true);
    final String id = await _openSeededNote(tester, journal);

    await tester.enterText(find.byKey(const Key('note-title')), 'Paused edit');
    await tester.pump(const Duration(milliseconds: 100));
    expect(await journal.repository.loadDraft(id), null);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    await tester.pump();
    final EditorDraft? draft = await journal.repository.loadDraft(id);
    expect(draft, isNot(null));
    expect(draft!.title, 'Paused edit');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    await closeFieldNotes(tester, journal);
  });

  testWidgets('a draft identical to the saved note is not offered', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await TestJournal.create(seeded: true);
    final List<Note> notes = await journal.repository.watchNotes().first;
    final Note note = notes.firstWhere(
      (Note n) => n.title == 'SQLite full-text search',
    );
    await journal.repository.saveDraft(
      EditorDraft(
        key: note.id,
        title: note.title,
        body: note.body,
        tagNames: <String>[for (final Tag t in note.tags) t.name],
        pinned: note.pinned,
        updatedAt: testNow,
        baseRevision: note.revision,
      ),
    );
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/notes/${note.id}',
    );
    expect(find.text('Restore unsaved draft?'), findsNothing);
    expect(await journal.repository.loadDraft(note.id), null);

    await closeFieldNotes(tester, journal);
  });
}
