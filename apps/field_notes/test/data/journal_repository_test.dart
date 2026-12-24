import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 17, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<List<String>> titles({
    NoteSort sort = NoteSort.updated,
    String? tagId,
  }) async {
    final List<Note> notes = await repo
        .watchNotes(sort: sort, tagId: tagId)
        .first;
    return notes.map((Note n) => n.title).toList();
  }

  test('a new database is empty and starts at schema version 3', () async {
    expect(await titles(), isEmpty);
    expect(db.schemaVersion, 3);
    final stats = await repo.stats();
    expect(stats.noteCount, 0);
    expect(stats.tagCount, 0);
  });

  test('creates a note with stable id, timestamps, and tags', () async {
    final String id = await repo.createNote(
      const NoteDraft(
        title: '  Drift streams ',
        body: ' watch() re-runs queries. ',
        tagNames: <String>['Flutter', '#drift'],
      ),
    );
    expect(id, startsWith('note_'));
    final Note note = (await repo.findNote(id))!;
    expect(note.title, 'Drift streams');
    expect(note.body, 'watch() re-runs queries.');
    expect(note.createdAt, now);
    expect(note.updatedAt, now);
    expect(note.revision, 1);
    expect(note.tags.map((Tag t) => t.name), <String>['drift', 'Flutter']);
    expect(note.tags.every((Tag t) => t.revision == 1), isTrue);
  });

  test('rejects an empty title and an invalid tag', () async {
    expect(
      () => repo.createNote(const NoteDraft(title: '   ')),
      throwsArgumentError,
    );
    expect(
      () => repo.createNote(
        const NoteDraft(title: 'ok', tagNames: <String>['a,b']),
      ),
      throwsArgumentError,
    );
    expect(await titles(), isEmpty);
  });

  test('updates change text, tags, and updatedAt but keep createdAt', () async {
    final String id = await repo.createNote(
      const NoteDraft(title: 'First', tagNames: <String>['A', 'B']),
    );
    now = now.add(const Duration(hours: 2));
    await repo.updateNote(
      id,
      const NoteDraft(
        title: 'Second',
        body: 'Body',
        tagNames: <String>['B', 'C'],
      ),
    );
    final Note note = (await repo.findNote(id))!;
    expect(note.title, 'Second');
    expect(note.body, 'Body');
    expect(note.createdAt, DateTime(2026, 12, 17, 9, 30));
    expect(note.updatedAt, now);
    expect(note.tags.map((Tag t) => t.name), <String>['B', 'C']);
    expect(note.revision, 2);
  });

  test('updating a missing note fails', () async {
    expect(
      () => repo.updateNote('nope', const NoteDraft(title: 'x')),
      throwsStateError,
    );
  });

  test('delete is a soft delete that restore undoes', () async {
    final String id = await repo.createNote(
      const NoteDraft(title: 'Keep me', tagNames: <String>['T']),
    );
    await repo.deleteNote(id);
    expect(await titles(), isEmpty);
    expect(await repo.findNote(id), isNull);
    expect(await repo.watchNote(id).first, isNull);

    // The row is still there as a tombstone.
    final tombstones = await db
        .customSelect(
          'SELECT count(*) AS c FROM notes WHERE deleted_at IS NOT NULL',
        )
        .getSingle();
    expect(tombstones.read<int>('c'), 1);
    expect((await repo.stats()).deletedNoteCount, 1);

    await repo.restoreNote(id);
    final Note restored = (await repo.findNote(id))!;
    expect(restored.tags.map((Tag t) => t.name), <String>['T']);
    expect(restored.revision, 3);
    expect((await repo.stats()).deletedNoteCount, 0);
  });

  test('note list puts pinned notes first and sorts the rest', () async {
    await repo.createNote(const NoteDraft(title: 'banana'));
    now = now.add(const Duration(minutes: 1));
    await repo.createNote(const NoteDraft(title: 'Apple'));
    now = now.add(const Duration(minutes: 1));
    final String old = await repo.createNote(
      const NoteDraft(title: 'cherry', pinned: true),
    );
    expect(old, isNotEmpty);

    expect(await titles(), <String>['cherry', 'Apple', 'banana']);
    expect(await titles(sort: NoteSort.title), <String>[
      'cherry',
      'Apple',
      'banana',
    ]);
    expect(await titles(sort: NoteSort.created), <String>[
      'cherry',
      'Apple',
      'banana',
    ]);

    now = now.add(const Duration(minutes: 1));
    final List<Note> all = await repo.watchNotes().first;
    final Note banana = all.firstWhere((Note n) => n.title == 'banana');
    await repo.updateNote(banana.id, const NoteDraft(title: 'banana'));
    expect(await titles(), <String>['cherry', 'banana', 'Apple']);
  });

  test('watchNotes emits again when a note changes', () async {
    final Stream<List<Note>> stream = repo.watchNotes();
    final Future<List<List<String>>> collected = stream
        .map((List<Note> notes) => notes.map((Note n) => n.title).toList())
        .take(2)
        .toList();
    await Future<void>.delayed(Duration.zero);
    await repo.createNote(const NoteDraft(title: 'Reactive'));
    expect(await collected, <List<String>>[
      <String>[],
      <String>['Reactive'],
    ]);
  });

  test('seeds sample notes once and keeps an emptied journal empty', () async {
    await repo.seedIfFirstLaunch();
    expect((await titles()).length, 6);
    for (final Note note in await repo.watchNotes().first) {
      await repo.deleteNote(note.id);
    }
    await repo.seedIfFirstLaunch();
    expect(await titles(), isEmpty);
  });

  test('pin, delete, and restore each bump the note revision', () async {
    final String id = await repo.createNote(const NoteDraft(title: 'Rev'));
    expect((await repo.findNote(id))!.revision, 1);

    await repo.setPinned(id, true);
    expect((await repo.findNote(id))!.revision, 2);
    expect((await repo.findNote(id))!.pinned, isTrue);

    await repo.setPinned(id, false);
    expect((await repo.findNote(id))!.revision, 3);

    await repo.deleteNote(id);
    final Note tombstone = (await repo.watchDeletedNotes().first).single;
    expect(tombstone.revision, 4);
    expect(tombstone.deletedAt, now);

    await repo.restoreNote(id);
    expect((await repo.findNote(id))!.revision, 5);
  });

  test('watchDeletedNotes lists tombstones newest first', () async {
    final String first = await repo.createNote(const NoteDraft(title: 'First'));
    now = now.add(const Duration(minutes: 1));
    final String second = await repo.createNote(
      const NoteDraft(title: 'Second'),
    );
    await repo.deleteNote(first);
    now = now.add(const Duration(minutes: 1));
    await repo.deleteNote(second);

    final List<Note> deleted = await repo.watchDeletedNotes().first;
    expect(deleted.map((Note n) => n.title), <String>['Second', 'First']);
    expect(await titles(), isEmpty);
  });

  test('permanentlyDeleteNote removes a tombstone and its links', () async {
    final String live = await repo.createNote(
      const NoteDraft(title: 'Live', tagNames: <String>['Keep']),
    );
    final String gone = await repo.createNote(
      const NoteDraft(title: 'Gone', tagNames: <String>['Drop']),
    );
    await repo.deleteNote(gone);

    await repo.permanentlyDeleteNote(live);
    expect(await repo.findNote(live), isNotNull);

    await repo.permanentlyDeleteNote(gone);
    expect(await repo.watchDeletedNotes().first, isEmpty);
    expect((await repo.findNote(live))!.title, 'Live');
    final notes = await db
        .customSelect('SELECT count(*) AS c FROM notes')
        .getSingle();
    expect(notes.read<int>('c'), 1);
    final links = await db
        .customSelect(
          "SELECT count(*) AS c FROM note_tags WHERE note_id = '$gone'",
        )
        .getSingle();
    expect(links.read<int>('c'), 0);
    expect(await repo.watchSearch('Gone').first, isEmpty);
    expect(
      (await repo.watchSearch('Live').first).map((h) => h.note.title),
      <String>['Live'],
    );
  });

  test('purgeDeletedNotes clears every tombstone and leaves live notes', () async {
    final String keep = await repo.createNote(const NoteDraft(title: 'Keep'));
    final String a = await repo.createNote(const NoteDraft(title: 'A'));
    final String b = await repo.createNote(const NoteDraft(title: 'B'));
    await repo.deleteNote(a);
    await repo.deleteNote(b);

    await repo.purgeDeletedNotes();
    expect(await repo.watchDeletedNotes().first, isEmpty);
    expect(await titles(), <String>['Keep']);
    expect((await repo.findNote(keep))!.revision, 1);
    expect((await repo.stats()).deletedNoteCount, 0);
  });
}
