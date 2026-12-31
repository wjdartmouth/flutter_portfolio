import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/journal_backup.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_version.dart';
import 'package:field_notes/features/journal/domain/search_hit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 31, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  void tick([int minutes = 1]) {
    now = now.add(Duration(minutes: minutes));
  }

  Future<List<NoteVersion>> versions(String id) =>
      repo.watchNoteVersions(id).first;

  Future<int> versionRows() async {
    final QueryRow row = await db
        .customSelect('SELECT count(*) AS c FROM note_versions')
        .getSingle();
    return row.read<int>('c');
  }

  Future<String> create({
    String title = 'Original title',
    String body = 'Original body',
    List<String> tags = const <String>['Study'],
    bool pinned = false,
  }) {
    return repo.createNote(
      NoteDraft(title: title, body: body, tagNames: tags, pinned: pinned),
    );
  }

  test('a new note has no versions', () async {
    final String id = await create();
    expect(await versions(id), isEmpty);
  });

  test(
    'editing title, body, tags, or pin saves the previous content',
    () async {
      final String id = await create();

      tick();
      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Second title',
          body: 'Original body',
          tagNames: <String>['Study'],
        ),
      );
      List<NoteVersion> history = await versions(id);
      expect(history, hasLength(1));
      expect(history.single.title, 'Original title');
      expect(history.single.body, 'Original body');
      expect(history.single.tagNames, <String>['Study']);
      expect(history.single.pinned, isFalse);
      expect(history.single.noteRevision, 1);
      expect(history.single.savedAt, now);
      expect(history.single.noteId, id);

      tick();
      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Second title',
          body: 'Second body',
          tagNames: <String>['Study'],
        ),
      );
      tick();
      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Second title',
          body: 'Second body',
          tagNames: <String>['Study', 'Kanji'],
        ),
      );
      tick();
      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Second title',
          body: 'Second body',
          tagNames: <String>['Study', 'Kanji'],
          pinned: true,
        ),
      );

      history = await versions(id);
      expect(history, hasLength(4));
      // Newest first.
      expect(history[0].pinned, isFalse);
      expect(history[0].tagNames, <String>['Kanji', 'Study']);
      expect(history[0].noteRevision, 4);
      expect(history[1].tagNames, <String>['Study']);
      expect(history[1].body, 'Second body');
      expect(history[1].noteRevision, 3);
      expect(history[2].body, 'Original body');
      expect(history[2].title, 'Second title');
      expect(history[2].noteRevision, 2);
      expect(history[3].title, 'Original title');
      expect(history[3].noteRevision, 1);
    },
  );

  test('a save that changes nothing does not create a version', () async {
    final String id = await create(tags: <String>['Study', 'Kanji']);
    tick();
    await repo.updateNote(
      id,
      const NoteDraft(
        title: '  Original title ',
        body: 'Original body  ',
        // Same tags, different order, case, and a leading #.
        tagNames: <String>['#kanji', 'study'],
      ),
    );
    expect(await versions(id), isEmpty);

    await repo.setPinned(id, false);
    expect(await versions(id), isEmpty);
  });

  test('pin and unpin snapshot the previous state', () async {
    final String id = await create();
    tick();
    await repo.setPinned(id, true);
    List<NoteVersion> history = await versions(id);
    expect(history, hasLength(1));
    expect(history.single.pinned, isFalse);

    tick();
    await repo.setPinned(id, false);
    history = await versions(id);
    expect(history, hasLength(2));
    expect(history.first.pinned, isTrue);
    expect(history.first.noteRevision, 2);
  });

  test('keeps at most the newest 20 versions per note', () async {
    final String id = await create(title: 'Edit 0');
    final String other = await create(title: 'Other note');
    for (var i = 1; i <= 25; i++) {
      tick();
      await repo.updateNote(
        id,
        NoteDraft(
          title: 'Edit $i',
          body: 'Original body',
          tagNames: <String>['Study'],
        ),
      );
    }
    tick();
    await repo.updateNote(other, const NoteDraft(title: 'Other edited'));

    final List<NoteVersion> history = await versions(id);
    expect(history, hasLength(NoteVersion.maxPerNote));
    expect(history.first.title, 'Edit 24');
    expect(history.last.title, 'Edit 5');
    expect(history.map((NoteVersion v) => v.title), isNot(contains('Edit 4')));
    expect(await versions(other), hasLength(1));
  });

  test(
    'restore writes the version back and snapshots the current note',
    () async {
      final String id = await create(
        title: 'First',
        body: 'First body',
        tags: <String>['Study'],
        pinned: true,
      );
      tick();
      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Second',
          body: 'Second body',
          tagNames: <String>['Kanji'],
        ),
      );
      final NoteVersion first = (await versions(id)).single;
      final int revisionBefore = (await repo.findNote(id))!.revision;

      tick();
      await repo.restoreNoteVersion(id, first.id);

      final Note restored = (await repo.findNote(id))!;
      expect(restored.title, 'First');
      expect(restored.body, 'First body');
      expect(restored.pinned, isTrue);
      expect(restored.tags.map((Tag t) => t.name), <String>['Study']);
      expect(restored.revision, revisionBefore + 1);

      final List<NoteVersion> history = await versions(id);
      expect(history, hasLength(2));
      expect(history.first.title, 'Second');
      expect(history.first.body, 'Second body');
      expect(history.first.pinned, isFalse);
      expect(history.first.tagNames, <String>['Kanji']);
      expect(history.first.noteRevision, revisionBefore);
      expect(history.last.id, first.id);

      // FTS5 follows the restored text and tags.
      expect(
        (await repo.watchSearch('First').first).map((SearchHit h) => h.note.id),
        <String>[id],
      );
      expect(await repo.watchSearch('Second').first, isEmpty);
      expect(
        (await repo.watchSearch('study').first).map((SearchHit h) => h.note.id),
        <String>[id],
      );

      // Undoing the restore: restore the version saved just before it.
      tick();
      await repo.restoreNoteVersion(id, history.first.id);
      final Note undone = (await repo.findNote(id))!;
      expect(undone.title, 'Second');
      expect(undone.tags.map((Tag t) => t.name), <String>['Kanji']);
      expect(undone.pinned, isFalse);
      expect(
        (await repo.watchSearch('Second').first).map(
          (SearchHit h) => h.note.id,
        ),
        <String>[id],
      );
    },
  );

  test('restore recreates or revives tags that no longer exist', () async {
    final String id = await create(tags: <String>['Gone', 'Retired']);
    tick();
    await repo.updateNote(
      id,
      const NoteDraft(title: 'Original title', body: 'Original body'),
    );
    final NoteVersion original = (await versions(id)).single;
    expect(original.tagNames, <String>['Gone', 'Retired']);

    final List<TagWithCount> tags = await repo.watchTags().first;
    final String gone = tags
        .firstWhere((TagWithCount t) => t.tag.name == 'Gone')
        .tag
        .id;
    final String retired = tags
        .firstWhere((TagWithCount t) => t.tag.name == 'Retired')
        .tag
        .id;
    await repo.deleteTag(gone);
    await repo.deleteTag(retired);
    // Purge the "Gone" tag row entirely so restore has to create it again.
    await db.customStatement("DELETE FROM note_tags WHERE tag_id = '$gone'");
    await db.customStatement("DELETE FROM tags WHERE id = '$gone'");

    tick();
    await repo.restoreNoteVersion(id, original.id);
    final Note restored = (await repo.findNote(id))!;
    expect(restored.tags.map((Tag t) => t.name), <String>['Gone', 'Retired']);
    final List<TagWithCount> live = await repo.watchTags().first;
    expect(live.map((TagWithCount t) => t.tag.name), <String>[
      'Gone',
      'Retired',
    ]);
    expect(
      live.firstWhere((TagWithCount t) => t.tag.name == 'Retired').tag.id,
      retired,
    );
    expect(
      (await repo.watchSearch('retired').first).map((SearchHit h) => h.note.id),
      <String>[id],
    );
  });

  test('restore refuses a missing note or a version of another note', () async {
    final String a = await create(title: 'Note A');
    final String b = await create(title: 'Note B');
    tick();
    await repo.updateNote(a, const NoteDraft(title: 'Note A edited'));
    final NoteVersion versionOfA = (await versions(a)).single;

    await expectLater(
      repo.restoreNoteVersion(b, versionOfA.id),
      throwsStateError,
    );
    expect(await repo.findNoteVersion(b, versionOfA.id), isNull);
    expect((await repo.findNoteVersion(a, versionOfA.id))?.title, 'Note A');

    await repo.deleteNote(a);
    await expectLater(
      repo.restoreNoteVersion(a, versionOfA.id),
      throwsStateError,
    );
  });

  test('soft delete and undo keep versions', () async {
    final String id = await create();
    tick();
    await repo.updateNote(id, const NoteDraft(title: 'Edited'));
    expect(await versions(id), hasLength(1));

    await repo.deleteNote(id);
    expect(await versions(id), hasLength(1));
    await repo.restoreNote(id);
    final List<NoteVersion> history = await versions(id);
    expect(history, hasLength(1));
    expect(history.single.title, 'Original title');
  });

  test('permanent delete and empty trash remove versions', () async {
    final String keep = await create(title: 'Live note');
    tick();
    await repo.updateNote(keep, const NoteDraft(title: 'Live note edited'));
    final String purge = await create(title: 'Purge me');
    tick();
    await repo.updateNote(purge, const NoteDraft(title: 'Purge me edited'));
    final String trash = await create(title: 'Trash me');
    tick();
    await repo.updateNote(trash, const NoteDraft(title: 'Trash me edited'));
    expect(await versionRows(), 3);

    await repo.deleteNote(purge);
    await repo.permanentlyDeleteNote(purge);
    expect(await versions(purge), isEmpty);
    expect(await versionRows(), 2);

    // A live note is never purged, so its versions stay too.
    await repo.permanentlyDeleteNote(keep);
    expect(await versions(keep), hasLength(1));

    await repo.deleteNote(trash);
    await repo.purgeDeletedNotes();
    expect(await versions(trash), isEmpty);
    expect(await versions(keep), hasLength(1));
    expect(await versionRows(), 1);
  });

  test('backups round-trip version history', () async {
    final String id = await create();
    tick();
    await repo.updateNote(
      id,
      const NoteDraft(
        title: 'Edited',
        body: 'Edited body',
        tagNames: <String>['Kanji'],
      ),
    );
    tick();
    await repo.setPinned(id, true);
    final String trashed = await create(title: 'Trashed');
    tick();
    await repo.updateNote(trashed, const NoteDraft(title: 'Trashed edited'));
    await repo.deleteNote(trashed);

    final JournalBackup backup = await repo.exportBackup();
    expect(backup.noteVersions, hasLength(3));
    final JournalBackup decoded = JournalBackup.decode(backup.encode());
    expect(decoded.noteVersions, hasLength(3));
    expect(backup.encode(), contains('"note_versions"'));

    // Change the journal after the backup.
    tick();
    await repo.updateNote(
      id,
      const NoteDraft(
        title: 'Later edit',
        pinned: true,
        tagNames: <String>['Kanji'],
      ),
    );
    await repo.purgeDeletedNotes();

    await repo.restoreBackup(decoded);
    final List<NoteVersion> history = await versions(id);
    expect(history.map((NoteVersion v) => v.title), <String>[
      'Edited',
      'Original title',
    ]);
    expect(history.last.tagNames, <String>['Study']);
    expect(history.first.noteRevision, 2);
    // Versions of a note in Recently Deleted come back with it.
    expect(await versions(trashed), hasLength(1));

    tick();
    await repo.restoreNoteVersion(id, history.last.id);
    final Note restored = (await repo.findNote(id))!;
    expect(restored.title, 'Original title');
    expect(restored.pinned, isFalse);
    expect(restored.tags.map((Tag t) => t.name), <String>['Study']);
  });

  test('a backup without versions clears version history', () async {
    final String id = await create();
    tick();
    await repo.updateNote(id, const NoteDraft(title: 'Edited'));
    final JournalBackup backup = await repo.exportBackup();

    // A backup written before schema version 5 has no note_versions field.
    final JournalBackup old = JournalBackup.decode(_withoutVersions(backup));
    expect(old.noteVersions, isNull);

    tick();
    await repo.updateNote(id, const NoteDraft(title: 'Edited again'));
    expect(await versions(id), hasLength(2));

    await repo.restoreBackup(old);
    expect(await versionRows(), 0);
    expect((await repo.findNote(id))!.title, 'Edited');
  });

  test('a backup with a version of a missing note is refused', () async {
    final String id = await create();
    tick();
    await repo.updateNote(id, const NoteDraft(title: 'Edited'));
    final String encoded = (await repo.exportBackup()).encode();
    final String broken = encoded.replaceFirst(
      '"note_id": "$id"',
      '"note_id": "note_missing"',
    );
    expect(
      () => JournalBackup.decode(broken),
      throwsA(isA<BackupFormatException>()),
    );
    final String badTags = encoded.replaceFirst(
      '"tag_names": [',
      '"tag_names": [1, ',
    );
    expect(
      () => JournalBackup.decode(badTags),
      throwsA(isA<BackupFormatException>()),
    );
  });
}

String _withoutVersions(JournalBackup backup) {
  final String encoded = backup.encode();
  final int start = encoded.indexOf(',\n  "note_versions"');
  if (start < 0) {
    throw StateError('Backup has no note_versions field.');
  }
  final String head = encoded.substring(0, start);
  final String stripped = '$head\n}';
  return stripped;
}
