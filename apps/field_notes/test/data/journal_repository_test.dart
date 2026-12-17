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

  test('a new database is empty and starts at schema version 1', () async {
    expect(await titles(), isEmpty);
    expect(db.schemaVersion, 1);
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
    expect(note.tags.map((Tag t) => t.name), <String>['drift', 'Flutter']);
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
}
