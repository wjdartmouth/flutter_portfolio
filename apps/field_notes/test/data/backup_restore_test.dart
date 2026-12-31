import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/editor_draft.dart';
import 'package:field_notes/features/journal/domain/journal_backup.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/settings/data/backup_service.dart';
import 'package:field_notes/features/settings/data/backup_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 20, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<List<Map<String, Object?>>> rows(String sql) async {
    final List<QueryRow> result = await db.customSelect(sql).get();
    return <Map<String, Object?>>[
      for (final QueryRow row in result) Map<String, Object?>.of(row.data),
    ];
  }

  /// Every journal row, tombstones included, for comparing before and after.
  Future<Map<String, Object?>> dumpJournal() async {
    return <String, Object?>{
      'notes': await rows('SELECT * FROM notes ORDER BY id'),
      'tags': await rows('SELECT * FROM tags ORDER BY id'),
      'links': await rows('SELECT * FROM note_tags ORDER BY note_id, tag_id'),
      // Keyed by note id: rowids can change when rows are re-inserted.
      'fts': await rows(
        'SELECT n.id, f.title, f.body, f.tags FROM notes_fts f '
        'JOIN notes n ON n.rowid = f.rowid ORDER BY n.id',
      ),
      'meta': await rows('SELECT * FROM app_meta ORDER BY key'),
    };
  }

  Future<List<String>> searchTitles(String query) async {
    return (await repo.watchSearch(query).first)
        .map((hit) => hit.note.title)
        .toList();
  }

  /// Builds a journal with edits, pins, tombstones, and a removed tag.
  Future<Map<String, String>> buildJournal() async {
    final String kanji = await repo.createNote(
      const NoteDraft(
        title: 'Kanji radicals',
        body: 'Radicals hint at meaning.',
        tagNames: <String>['Japanese', 'Study'],
        pinned: true,
      ),
    );
    now = now.add(const Duration(hours: 1));
    await repo.updateNote(
      kanji,
      const NoteDraft(
        title: 'Kanji radicals',
        body: 'Radicals hint at meaning and sometimes sound.',
        tagNames: <String>['Japanese'],
        pinned: true,
      ),
    );
    now = now.add(const Duration(hours: 1));
    final String drift = await repo.createNote(
      const NoteDraft(
        title: 'Drift streams',
        body: 'watch() re-runs when a table changes.',
        tagNames: <String>['Flutter'],
      ),
    );
    now = now.add(const Duration(hours: 1));
    final String trashed = await repo.createNote(
      const NoteDraft(title: 'Old draft idea', body: 'Nothing useful here.'),
    );
    await repo.deleteNote(trashed);
    final List<TagWithCount> tags = await repo.watchTags().first;
    final String flutter = tags
        .firstWhere((TagWithCount t) => t.tag.name == 'Flutter')
        .tag
        .id;
    await repo.deleteTag(flutter);
    return <String, String>{'kanji': kanji, 'drift': drift, 'trashed': trashed};
  }

  test(
    'export includes tombstones, tags, links, pins, and revisions',
    () async {
      final Map<String, String> ids = await buildJournal();
      final JournalBackup backup = await repo.exportBackup();

      expect(backup.schemaVersion, 5);
      expect(backup.formatVersion, 1);
      expect(backup.createdAt, now);
      expect(backup.notes, hasLength(3));
      expect(backup.liveNoteCount, 2);
      expect(backup.deletedNoteCount, 1);

      final BackupNote kanji = backup.notes.firstWhere(
        (BackupNote n) => n.id == ids['kanji'],
      );
      expect(kanji.pinned, isTrue);
      expect(kanji.revision, 2);

      final BackupNote trashed = backup.notes.firstWhere(
        (BackupNote n) => n.id == ids['trashed'],
      );
      expect(trashed.deletedAt, isNotNull);
      expect(trashed.revision, 2);

      // Japanese, Study, and the deleted Flutter tag.
      expect(backup.tags, hasLength(3));
      expect(
        backup.tags.where((BackupTag t) => t.deletedAt != null).single.name,
        'Flutter',
      );
      // Live and tombstoned links, including the removed Study link.
      expect(backup.noteTags, hasLength(3));
      expect(
        backup.noteTags.where((BackupNoteTag l) => l.deletedAt != null),
        hasLength(2),
      );
    },
  );

  test(
    'export, encode, decode, and restore round trip into a changed journal',
    () async {
      await repo.seedIfFirstLaunch();
      final Map<String, String> ids = await buildJournal();
      final String encoded = (await repo.exportBackup()).encode();
      final Map<String, Object?> before = await dumpJournal();

      // Change the journal after the backup.
      now = now.add(const Duration(days: 1));
      await repo.updateNote(
        ids['drift']!,
        const NoteDraft(title: 'Changed later', body: 'Different text.'),
      );
      await repo.deleteNote(ids['kanji']!);
      await repo.restoreNote(ids['trashed']!);
      await repo.createNote(const NoteDraft(title: 'Added later'));
      expect(await dumpJournal(), isNot(equals(before)));

      final JournalBackup decoded = JournalBackup.decode(encoded);
      await repo.restoreBackup(decoded);

      expect(await dumpJournal(), equals(before));

      final List<Note> live = await repo.watchNotes().first;
      expect(live.map((Note n) => n.id), contains(ids['kanji']));
      final Note kanji = live.firstWhere((Note n) => n.id == ids['kanji']);
      expect(kanji.pinned, isTrue);
      expect(kanji.revision, 2);
      expect(kanji.tags.map((Tag t) => t.name), <String>['Japanese']);

      final List<Note> deleted = await repo.watchDeletedNotes().first;
      expect(deleted.map((Note n) => n.id), <String>[ids['trashed']!]);

      // Search finds restored notes, by body and by tag name, and not
      // tombstones or content added after the backup.
      expect(await searchTitles('radicals'), <String>['Kanji radicals']);
      expect(
        await searchTitles('japanese'),
        containsAll(<String>['Kanji radicals', '敬語: 尊敬語と謙譲語']),
      );
      expect(await searchTitles('watch'), <String>['Drift streams']);
      expect(await searchTitles('different'), isEmpty);
      expect(await searchTitles('Added'), isEmpty);
      expect(await searchTitles('useful'), isEmpty);
    },
  );

  test('lists update reactively after a restore', () async {
    await buildJournal();
    final JournalBackup backup = await repo.exportBackup();
    await repo.createNote(const NoteDraft(title: 'Added later'));

    final Future<List<String>> next = repo
        .watchNotes()
        .map((List<Note> notes) => notes.map((Note n) => n.title).toList())
        .firstWhere((List<String> titles) => !titles.contains('Added later'));
    await repo.restoreBackup(backup);
    expect(await next, <String>['Kanji radicals', 'Drift streams']);
  });

  test(
    'restore rebuilds an FTS index that has drifted from the tables',
    () async {
      await buildJournal();
      final JournalBackup backup = await repo.exportBackup();
      // Damage the index behind the triggers' back.
      await db.customStatement("DELETE FROM notes_fts");
      await db.customStatement(
        "INSERT INTO notes_fts(rowid, title, body, tags) VALUES (999, 'ghost', '', '')",
      );
      expect(await searchTitles('radicals'), isEmpty);

      await repo.restoreBackup(backup);
      expect(await searchTitles('radicals'), <String>['Kanji radicals']);
      expect(await searchTitles('ghost'), isEmpty);
      final List<Map<String, Object?>> integrity = await rows(
        "SELECT count(*) AS c FROM notes_fts WHERE notes_fts MATCH 'streams'",
      );
      expect(integrity.single['c'], 1);
    },
  );

  test(
    'restore keeps the samples-seeded flag so samples do not return',
    () async {
      final JournalBackup empty = await repo.exportBackup();
      await repo.seedIfFirstLaunch();
      expect(await repo.watchNotes().first, isNotEmpty);

      // Restore a backup of an empty journal taken before seeding.
      await repo.restoreBackup(empty);
      expect(await repo.watchNotes().first, isEmpty);
      await repo.seedIfFirstLaunch();
      expect(await repo.watchNotes().first, isEmpty);
      final List<Map<String, Object?>> meta = await rows(
        "SELECT value FROM app_meta WHERE key = 'seeded.v1'",
      );
      expect(meta.single['value'], 'true');
    },
  );

  test('restore clears unsaved drafts and recent searches', () async {
    await buildJournal();
    final JournalBackup backup = await repo.exportBackup();
    await repo.saveDraft(
      EditorDraft(
        key: 'new',
        title: 'Half written',
        body: '',
        tagNames: const <String>[],
        pinned: false,
        updatedAt: now,
      ),
    );
    await repo.recordRecentSearch('kanji');
    await repo.restoreBackup(backup);
    expect(await repo.loadDraft('new'), null);
    expect(await repo.watchRecentSearches().first, isEmpty);
  });

  group('BackupService', () {
    late InMemoryBackupStore store;
    late BackupService service;

    setUp(() {
      store = InMemoryBackupStore(clock: () => now);
      service = BackupService(repository: repo, store: store, clock: () => now);
    });

    test('creates backups and lists them newest first', () async {
      await buildJournal();
      final BackupEntry first = await service.createBackup();
      now = now.add(const Duration(days: 1));
      await repo.createNote(const NoteDraft(title: 'Added later'));
      final BackupEntry second = await service.createBackup();

      expect(first.name, startsWith('fieldnotes-backup-'));
      expect(first.name, endsWith('.json'));
      final List<BackupEntry> list = await service.listBackups();
      expect(list.map((BackupEntry e) => e.name), <String>[
        second.name,
        first.name,
      ]);
      expect(list.first.noteCount, 3);
      expect(list.last.noteCount, 2);
      expect(list.last.deletedNoteCount, 1);
      expect(list.first.sizeBytes, greaterThan(100));
    });

    test(
      'invalid backups are rejected and leave the journal untouched',
      () async {
        await buildJournal();
        final Map<String, Object?> before = await dumpJournal();
        final String good = (await repo.exportBackup()).encode();
        final Map<String, Object?> wrongVersion =
            jsonDecode(good) as Map<String, Object?>..['format_version'] = 99;
        final Map<String, Object?> badType =
            jsonDecode(good) as Map<String, Object?>;
        ((badType['notes']! as List<Object?>).first!
                as Map<String, Object?>)['pinned'] =
            'yes';

        final Map<String, String> bad = <String, String>{
          'broken.json': '{"format": "fieldnotes-backup",',
          'other.json': '{"hello": "world"}',
          'future.json': jsonEncode(wrongVersion),
          'types.json': jsonEncode(badType),
        };
        for (final MapEntry<String, String> entry in bad.entries) {
          store.put(entry.key, entry.value);
          await expectLater(
            service.restoreBackup(entry.key),
            throwsA(isA<BackupFormatException>()),
            reason: entry.key,
          );
          expect(await dumpJournal(), equals(before), reason: entry.key);
        }

        final List<BackupEntry> list = await service.listBackups();
        expect(list.where((BackupEntry e) => !e.isReadable), hasLength(4));
      },
    );

    test('delete removes only that backup file', () async {
      await service.createBackup();
      now = now.add(const Duration(minutes: 1));
      final BackupEntry keep = await service.createBackup();
      final String remove = store.names.firstWhere(
        (String name) => name != keep.name,
      );
      await service.deleteBackup(remove);
      expect(
        (await service.listBackups()).map((BackupEntry e) => e.name),
        <String>[keep.name],
      );
    });
  });

  test(
    'DocumentsBackupStore writes, lists, reads, and deletes files',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync('fn_backups_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final DocumentsBackupStore store = DocumentsBackupStore(
        documentsDirectory: () async => dir,
      );

      expect(await store.list(), isEmpty);
      final String a = await store.write('fieldnotes-backup-a', '{"a": 1}');
      final String b = await store.write('fieldnotes-backup-a', '{"a": 2}');
      expect(a, 'fieldnotes-backup-a.json');
      expect(b, 'fieldnotes-backup-a-2.json');
      expect(Directory('${dir.path}/backups').existsSync(), isTrue);

      final List<StoredBackupFile> files = await store.list();
      expect(files.map((StoredBackupFile f) => f.name).toSet(), <String>{a, b});
      expect(
        files.firstWhere((StoredBackupFile f) => f.name == a).sizeBytes,
        8,
      );
      expect(await store.read(b), '{"a": 2}');

      await store.delete(a);
      expect((await store.list()).map((StoredBackupFile f) => f.name), <String>[
        b,
      ]);
      expect(() => store.read('../escape.json'), throwsArgumentError);
    },
  );
}
