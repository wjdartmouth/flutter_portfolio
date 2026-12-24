import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/editor_draft.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DriftJournalRepository repo;
  final DateTime now = DateTime.utc(2026, 12, 24, 9, 30);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  EditorDraft draft(
    String key, {
    String title = 'Half written',
    String body = 'More to come',
    List<String> tags = const <String>['Study', 'Draft'],
    bool pinned = true,
    int? baseRevision,
  }) {
    return EditorDraft(
      key: key,
      title: title,
      body: body,
      tagNames: tags,
      pinned: pinned,
      updatedAt: now,
      baseRevision: baseRevision,
    );
  }

  test('saves, loads, replaces, and clears a draft', () async {
    expect(await repo.loadDraft('new'), null);

    await repo.saveDraft(draft('new', baseRevision: null));
    final EditorDraft? loaded = await repo.loadDraft('new');
    expect(loaded!.title, 'Half written');
    expect(loaded.body, 'More to come');
    expect(loaded.key, 'new');
    expect(loaded.tagNames, <String>['Study', 'Draft']);
    expect(loaded.pinned, isTrue);
    expect(loaded.updatedAt.toUtc(), now);

    await repo.saveDraft(draft('new', title: 'Half written, continued'));
    expect((await repo.loadDraft('new'))!.title, 'Half written, continued');

    await repo.clearDraft('new');
    expect(await repo.loadDraft('new'), null);
    // Clearing a missing draft is fine.
    await repo.clearDraft('new');
  });

  test('drafts are kept separately per key', () async {
    await repo.saveDraft(draft('new', title: 'Blank new note'));
    await repo.saveDraft(draft('new:tag_1', title: 'From a tag'));
    await repo.saveDraft(draft('note_a', title: 'Editing A', baseRevision: 2));

    expect((await repo.loadDraft('new'))!.title, 'Blank new note');
    expect((await repo.loadDraft('new:tag_1'))!.title, 'From a tag');
    expect((await repo.loadDraft('note_a'))!.baseRevision, 2);

    await repo.clearDraft('new');
    expect(await repo.loadDraft('new'), null);
    expect(await repo.loadDraft('new:tag_1'), isNot(null));
  });

  test('drafts are stored in the note_drafts table', () async {
    await repo.saveDraft(draft('note_b'));
    final QueryRow row = await db
        .customSelect('SELECT count(*) AS c FROM note_drafts')
        .getSingle();
    expect(row.read<int>('c'), 1);
  });

  test('deleting a note clears its draft', () async {
    final String id = await repo.createNote(const NoteDraft(title: 'Note A'));
    await repo.saveDraft(draft(id));
    await repo.deleteNote(id);
    expect(await repo.loadDraft(id), null);
  });

  test(
    'permanent delete and empty trash clear drafts of purged notes',
    () async {
      final String a = await repo.createNote(const NoteDraft(title: 'Note A'));
      final String b = await repo.createNote(const NoteDraft(title: 'Note B'));
      await repo.deleteNote(a);
      await repo.deleteNote(b);
      // A draft written after the delete, for example by an editor still open.
      await repo.saveDraft(draft(a));
      await repo.saveDraft(draft(b));
      await repo.saveDraft(draft('new'));

      await repo.permanentlyDeleteNote(a);
      expect(await repo.loadDraft(a), null);
      expect(await repo.loadDraft(b), isNot(null));

      await repo.purgeDeletedNotes();
      expect(await repo.loadDraft(b), null);
      // The new-note draft is not tied to a deleted note.
      expect(await repo.loadDraft('new'), isNot(null));
    },
  );

  test('draft keys', () {
    expect(EditorDraft.keyFor(), 'new');
    expect(EditorDraft.keyFor(initialTagId: 'tag_9'), 'new:tag_9');
    expect(
      EditorDraft.keyFor(noteId: 'note_1', initialTagId: 'tag_9'),
      'note_1',
    );
  });

  test('matches compares writing the way the editor does', () {
    final EditorDraft d = draft('new', tags: <String>['Study']);
    expect(
      d.matches(
        title: 'Half written',
        body: 'More to come',
        tagNames: <String>['#study'],
        pinned: true,
      ),
      isTrue,
    );
    expect(
      d.matches(
        title: 'Half written',
        body: 'More to come',
        tagNames: <String>['Study'],
        pinned: false,
      ),
      isFalse,
    );
  });
}
