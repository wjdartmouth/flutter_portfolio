import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/editor_draft.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/note_version.dart';
import 'package:field_notes/features/journal/domain/search_hit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Schema 1 as FieldNotes first shipped it on 17 December 2026.
const String _v1Notes = '''
CREATE TABLE IF NOT EXISTS "notes" ("id" TEXT NOT NULL, "title" TEXT NOT NULL, "body" TEXT NOT NULL DEFAULT '', "pinned" INTEGER NOT NULL DEFAULT 0 CHECK ("pinned" IN (0, 1)), "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"));
''';

const String _v1Tags = '''
CREATE TABLE IF NOT EXISTS "tags" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "normalized_name" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("id"));
''';

const String _v1NoteTags = '''
CREATE TABLE IF NOT EXISTS "note_tags" ("note_id" TEXT NOT NULL REFERENCES notes (id), "tag_id" TEXT NOT NULL REFERENCES tags (id), "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, PRIMARY KEY ("note_id", "tag_id"));
''';

const String _v1AppMeta = '''
CREATE TABLE IF NOT EXISTS "app_meta" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
''';

const String _liveTags = '''
(SELECT coalesce(group_concat(t.name, ' '), '')
   FROM note_tags nt
   JOIN tags t ON t.id = nt.tag_id
  WHERE nt.note_id = n.id
    AND nt.deleted_at IS NULL
    AND t.deleted_at IS NULL)''';

/// Schema 2 as shipped on 21 December 2026: schema 1 plus `revision` and the
/// two list indexes.
const String _v2Notes = '''
CREATE TABLE "notes" ("id" TEXT NOT NULL, "title" TEXT NOT NULL, "body" TEXT NOT NULL DEFAULT '', "pinned" INTEGER NOT NULL DEFAULT 0 CHECK ("pinned" IN (0, 1)), "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "revision" INTEGER NOT NULL DEFAULT 1, PRIMARY KEY ("id"));
''';

const String _v2Tags = '''
CREATE TABLE "tags" ("id" TEXT NOT NULL, "name" TEXT NOT NULL, "normalized_name" TEXT NOT NULL, "created_at" INTEGER NOT NULL, "updated_at" INTEGER NOT NULL, "deleted_at" INTEGER NULL, "revision" INTEGER NOT NULL DEFAULT 1, PRIMARY KEY ("id"));
''';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempDir;
  late File dbFile;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('field_notes_v1_');
    dbFile = File('${tempDir.path}/field_notes.sqlite');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test(
    'migrates a real v1 database to v5 without losing notes, tags, or search',
    () async {
      _writeV1Database(dbFile);

      final AppDatabase db = AppDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);
      final DriftJournalRepository repo = DriftJournalRepository(
        db,
        clock: () => DateTime.utc(2026, 12, 21, 10),
      );

      expect(db.schemaVersion, 5);
      final QueryRow version = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.first, 5);

      final List<Note> live = await repo.watchNotes().first;
      expect(live.map((Note n) => n.title).toSet(), <String>{
        'Migrated note',
        'Pinned kanji',
      });
      expect(live.every((Note n) => n.revision == 1), isTrue);

      final Note migrated = live.firstWhere(
        (Note n) => n.title == 'Migrated note',
      );
      expect(migrated.body, 'kanji body');
      expect(migrated.tags.map((Tag t) => t.name), <String>['Study']);
      expect(migrated.tags.single.revision, 1);

      final List<Note> deleted = await repo.watchDeletedNotes().first;
      expect(deleted, hasLength(1));
      expect(deleted.single.title, 'Deleted later');
      expect(deleted.single.revision, 1);
      expect(deleted.single.deletedAt, isNotNull);

      final QueryRow noteCount = await db
          .customSelect('SELECT count(*) AS c FROM notes')
          .getSingle();
      expect(noteCount.read<int>('c'), 3);
      final QueryRow tagCount = await db
          .customSelect('SELECT count(*) AS c FROM tags')
          .getSingle();
      expect(tagCount.read<int>('c'), 1);
      final QueryRow linkCount = await db
          .customSelect('SELECT count(*) AS c FROM note_tags')
          .getSingle();
      expect(linkCount.read<int>('c'), 2);
      final QueryRow meta = await db
          .customSelect("SELECT value FROM app_meta WHERE key = 'seeded.v1'")
          .getSingle();
      expect(meta.read<String>('value'), 'true');

      final List<QueryRow> indexes = await db
          .customSelect(
            "SELECT name, sql FROM sqlite_master WHERE type = 'index'",
          )
          .get();
      final Map<String, String> indexSql = <String, String>{
        for (final QueryRow row in indexes)
          if (row.readNullable<String>('sql') != null)
            row.read<String>('name'): row.read<String>('sql'),
      };
      expect(indexSql.keys, contains(AppDatabase.notesListIndex));
      expect(indexSql.keys, contains(AppDatabase.noteTagsTagIndex));
      expect(
        indexSql[AppDatabase.notesListIndex],
        contains('deleted_at, pinned, updated_at'),
      );
      expect(
        indexSql[AppDatabase.noteTagsTagIndex],
        contains('tag_id, deleted_at'),
      );

      final List<SearchHit> hits = await repo.watchSearch('kanji').first;
      expect(hits.map((SearchHit h) => h.note.title).toSet(), <String>{
        'Migrated note',
        'Pinned kanji',
      });

      await repo.updateNote(
        migrated.id,
        const NoteDraft(
          title: 'Migrated note',
          body: 'kanji body, edited after upgrade',
          tagNames: <String>['Study'],
        ),
      );
      final Note edited = (await repo.findNote(migrated.id))!;
      expect(edited.revision, 2);
      expect(edited.body, 'kanji body, edited after upgrade');

      final QueryRow tagRevision = await db
          .customSelect('SELECT revision FROM tags LIMIT 1')
          .getSingle();
      expect(tagRevision.read<int>('revision'), 1);
    },
  );

  test(
    'migrates a real v2 database to v5, adding note_drafts without data loss',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync(
        'field_notes_v2_',
      );
      addTearDown(() {
        if (dir.existsSync()) {
          dir.deleteSync(recursive: true);
        }
      });
      final File file = File('${dir.path}/field_notes.sqlite');
      _writeV2Database(file);

      final AppDatabase db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final DriftJournalRepository repo = DriftJournalRepository(
        db,
        clock: () => DateTime.utc(2026, 12, 24, 10),
      );

      expect(db.schemaVersion, 5);
      final QueryRow version = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.first, 5);

      // Notes, including the tombstone, keep their revisions and tags.
      final List<Note> live = await repo.watchNotes().first;
      expect(live.map((Note n) => n.title).toList(), <String>[
        'Pinned kanji',
        'Edited twice',
      ]);
      final Note edited = live.last;
      expect(edited.revision, 3);
      expect(edited.body, 'kanji body, edited');
      expect(edited.tags.map((Tag t) => t.name), <String>['Study']);
      expect(live.first.pinned, isTrue);

      final List<Note> deleted = await repo.watchDeletedNotes().first;
      expect(deleted.single.title, 'Deleted later');
      expect(deleted.single.revision, 2);

      final List<TagWithCount> tags = await repo.watchTags().first;
      expect(tags.single.tag.name, 'Study');
      expect(tags.single.tag.revision, 2);
      expect(tags.single.noteCount, 2);

      Future<int> count(String table) async {
        final QueryRow row = await db
            .customSelect('SELECT count(*) AS c FROM $table')
            .getSingle();
        return row.read<int>('c');
      }

      expect(await count('notes'), 3);
      expect(await count('tags'), 2);
      expect(await count('note_tags'), 3);
      final QueryRow meta = await db
          .customSelect("SELECT value FROM app_meta WHERE key = 'seeded.v1'")
          .getSingle();
      expect(meta.read<String>('value'), 'true');

      final List<SearchHit> hits = await repo.watchSearch('kanji').first;
      expect(hits.map((SearchHit h) => h.note.title).toSet(), <String>{
        'Edited twice',
        'Pinned kanji',
      });
      expect(await repo.watchSearch('gone').first, isEmpty);

      // The new drafts table exists and is empty.
      final QueryRow draftsTable = await db
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'note_drafts'",
          )
          .getSingle();
      expect(draftsTable.read<String>('sql'), contains('"draft_key" TEXT'));
      expect(await count('note_drafts'), 0);

      await repo.saveDraft(
        EditorDraft(
          key: edited.id,
          title: 'Draft after upgrade',
          body: '',
          tagNames: const <String>['Study'],
          pinned: false,
          updatedAt: DateTime.utc(2026, 12, 24, 10),
          baseRevision: 3,
        ),
      );
      final EditorDraft? draft = await repo.loadDraft(edited.id);
      expect(draft?.title, 'Draft after upgrade');
      expect(draft?.tagNames, <String>['Study']);
      expect(draft?.baseRevision, 3);
      expect(await count('note_drafts'), 1);

      // The v2 indexes are still there.
      final List<QueryRow> indexes = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
          .get();
      final Set<String> names = <String>{
        for (final QueryRow row in indexes) row.read<String>('name'),
      };
      expect(names, contains(AppDatabase.notesListIndex));
      expect(names, contains(AppDatabase.noteTagsTagIndex));
    },
  );

  test('a new v5 database has the note_drafts, recent_searches, and note_versions tables', () async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    Future<int> tableCount(String name) async {
      final QueryRow row = await db
          .customSelect(
            "SELECT count(*) AS c FROM sqlite_master WHERE type = 'table' AND name = '$name'",
          )
          .getSingle();
      return row.read<int>('c');
    }

    expect(await tableCount('note_drafts'), 1);
    expect(await tableCount('recent_searches'), 1);
    expect(await tableCount('note_versions'), 1);
    final QueryRow versionIndex = await db
        .customSelect(
          "SELECT count(*) AS c FROM sqlite_master WHERE type = 'index' AND name = '${AppDatabase.noteVersionsIndex}'",
        )
        .getSingle();
    expect(versionIndex.read<int>('c'), 1);
    final QueryRow index = await db
        .customSelect(
          "SELECT count(*) AS c FROM sqlite_master WHERE type = 'index' AND name = '${AppDatabase.recentSearchesIndex}'",
        )
        .getSingle();
    expect(index.read<int>('c'), 1);
  });

  test('migrates a real v3 database to v5, adding recent_searches without data loss', () async {
    final Directory dir = Directory.systemTemp.createTempSync(
      'field_notes_v3_',
    );
    addTearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });
    final File file = File('${dir.path}/field_notes.sqlite');
    _writeV3Database(file);

    final AppDatabase db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    DateTime now = DateTime.utc(2026, 12, 28, 10);
    final DriftJournalRepository repo = DriftJournalRepository(
      db,
      clock: () => now,
    );

    expect(db.schemaVersion, 5);
    final QueryRow version = await db
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.data.values.first, 5);

    final List<Note> live = await repo.watchNotes().first;
    expect(live.map((Note n) => n.title).toList(), <String>[
      'Pinned kanji',
      'Edited twice',
    ]);
    final Note edited = live.last;
    expect(edited.revision, 3);
    expect(edited.body, 'kanji body, edited');
    expect(edited.tags.map((Tag t) => t.name), <String>['Study']);
    expect(live.first.pinned, isTrue);

    final List<Note> deleted = await repo.watchDeletedNotes().first;
    expect(deleted.single.title, 'Deleted later');
    expect(deleted.single.revision, 2);

    final List<TagWithCount> tags = await repo.watchTags().first;
    expect(tags.single.tag.name, 'Study');
    expect(tags.single.tag.revision, 2);
    expect(tags.single.noteCount, 2);

    Future<int> count(String table) async {
      final QueryRow row = await db
          .customSelect('SELECT count(*) AS c FROM $table')
          .getSingle();
      return row.read<int>('c');
    }

    expect(await count('notes'), 3);
    expect(await count('tags'), 2);
    expect(await count('note_tags'), 3);
    expect(await count('note_drafts'), 1);
    final QueryRow meta = await db
        .customSelect("SELECT value FROM app_meta WHERE key = 'seeded.v1'")
        .getSingle();
    expect(meta.read<String>('value'), 'true');

    final EditorDraft? draft = await repo.loadDraft(edited.id);
    expect(draft?.title, 'Draft from v3');
    expect(draft?.tagNames, <String>['Study']);

    final List<SearchHit> hits = await repo.watchSearch('kanji').first;
    expect(hits.map((SearchHit h) => h.note.title).toSet(), <String>{
      'Edited twice',
      'Pinned kanji',
    });
    expect(await repo.watchSearch('gone').first, isEmpty);
    expect(await repo.watchSearch('study').first, isNotEmpty);

    final QueryRow recentTable = await db
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'recent_searches'",
        )
        .getSingle();
    expect(
      recentTable.read<String>('sql'),
      contains('"normalized_query" TEXT'),
    );
    expect(await count('recent_searches'), 0);

    await repo.recordRecentSearch('  Kanji  ');
    final recent = await repo.watchRecentSearches().first;
    expect(recent.single.queryText, 'Kanji');
    expect(recent.single.normalizedQuery, 'kanji');
    expect(await count('recent_searches'), 1);

    now = now.add(const Duration(minutes: 1));
    await repo.recordRecentSearch('kanji practice');
    now = now.add(const Duration(minutes: 1));
    await repo.recordRecentSearch('KANJI');
    final List<String> queries = (await repo.watchRecentSearches().first)
        .map((search) => search.queryText)
        .toList();
    expect(queries, <String>['KANJI', 'kanji practice']);

    final List<QueryRow> indexes = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final Set<String> names = <String>{
      for (final QueryRow row in indexes) row.read<String>('name'),
    };
    expect(names, contains(AppDatabase.notesListIndex));
    expect(names, contains(AppDatabase.noteTagsTagIndex));
    expect(names, contains(AppDatabase.recentSearchesIndex));
  });
  test(
    'migrates a real v4 database to v5, adding note_versions without data loss',
    () async {
      final Directory dir = Directory.systemTemp.createTempSync(
        'field_notes_v4_',
      );
      addTearDown(() {
        if (dir.existsSync()) {
          dir.deleteSync(recursive: true);
        }
      });
      final File file = File('${dir.path}/field_notes.sqlite');
      _writeV4Database(file);

      final AppDatabase db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      DateTime now = DateTime.utc(2026, 12, 31, 10);
      final DriftJournalRepository repo = DriftJournalRepository(
        db,
        clock: () => now,
      );

      expect(db.schemaVersion, 5);
      final QueryRow version = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.first, 5);

      final List<Note> live = await repo.watchNotes().first;
      expect(live.map((Note n) => n.title).toList(), <String>[
        'Pinned kanji',
        'Edited twice',
      ]);
      final Note edited = live.last;
      expect(edited.revision, 3);
      expect(edited.body, 'kanji body, edited');
      expect(edited.tags.map((Tag t) => t.name), <String>['Study']);
      expect(live.first.pinned, isTrue);

      final List<Note> deleted = await repo.watchDeletedNotes().first;
      expect(deleted.single.title, 'Deleted later');
      expect(deleted.single.revision, 2);

      final List<TagWithCount> tags = await repo.watchTags().first;
      expect(tags.single.tag.name, 'Study');
      expect(tags.single.tag.revision, 2);
      expect(tags.single.noteCount, 2);

      Future<int> count(String table) async {
        final QueryRow row = await db
            .customSelect('SELECT count(*) AS c FROM $table')
            .getSingle();
        return row.read<int>('c');
      }

      expect(await count('notes'), 3);
      expect(await count('tags'), 2);
      expect(await count('note_tags'), 3);
      expect(await count('note_drafts'), 1);
      expect(await count('recent_searches'), 2);
      final QueryRow meta = await db
          .customSelect("SELECT value FROM app_meta WHERE key = 'seeded.v1'")
          .getSingle();
      expect(meta.read<String>('value'), 'true');

      final EditorDraft? draft = await repo.loadDraft(edited.id);
      expect(draft?.title, 'Draft from v3');
      expect(draft?.tagNames, <String>['Study']);

      final recent = await repo.watchRecentSearches().first;
      expect(recent.map((search) => search.queryText), <String>[
        'kanji practice',
        'Kanji',
      ]);

      final List<SearchHit> hits = await repo.watchSearch('kanji').first;
      expect(hits.map((SearchHit h) => h.note.title).toSet(), <String>{
        'Edited twice',
        'Pinned kanji',
      });
      expect(await repo.watchSearch('gone').first, isEmpty);
      expect(await repo.watchSearch('study').first, isNotEmpty);

      // The new versions table exists, is empty, and is indexed.
      final QueryRow versionsTable = await db
          .customSelect(
            "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'note_versions'",
          )
          .getSingle();
      expect(
        versionsTable.read<String>('sql'),
        contains('"note_revision" INTEGER'),
      );
      expect(versionsTable.read<String>('sql'), contains('"tag_names" TEXT'));
      expect(await count('note_versions'), 0);
      expect(await repo.watchNoteVersions(edited.id).first, isEmpty);

      // Version history works on the upgraded database.
      now = now.add(const Duration(minutes: 1));
      await repo.updateNote(
        edited.id,
        const NoteDraft(
          title: 'Edited after upgrade',
          body: 'kanji body, edited',
          tagNames: <String>['Study'],
        ),
      );
      List<NoteVersion> history = await repo.watchNoteVersions(edited.id).first;
      expect(history, hasLength(1));
      expect(history.single.title, 'Edited twice');
      expect(history.single.tagNames, <String>['Study']);
      expect(history.single.noteRevision, 3);

      now = now.add(const Duration(minutes: 1));
      await repo.restoreNoteVersion(edited.id, history.single.id);
      final Note restored = (await repo.findNote(edited.id))!;
      expect(restored.title, 'Edited twice');
      expect(restored.revision, 5);
      history = await repo.watchNoteVersions(edited.id).first;
      expect(history.map((NoteVersion v) => v.title), <String>[
        'Edited after upgrade',
        'Edited twice',
      ]);
      expect((await repo.watchSearch('upgrade').first), isEmpty);
      expect(
        (await repo.watchSearch('twice').first).map((SearchHit h) => h.note.id),
        <String>[edited.id],
      );

      final List<QueryRow> indexes = await db
          .customSelect(
            "SELECT name, sql FROM sqlite_master WHERE type = 'index'",
          )
          .get();
      final Map<String, String> indexSql = <String, String>{
        for (final QueryRow row in indexes)
          if (row.readNullable<String>('sql') != null)
            row.read<String>('name'): row.read<String>('sql'),
      };
      expect(indexSql.keys, contains(AppDatabase.notesListIndex));
      expect(indexSql.keys, contains(AppDatabase.noteTagsTagIndex));
      expect(indexSql.keys, contains(AppDatabase.recentSearchesIndex));
      expect(indexSql.keys, contains(AppDatabase.noteVersionsIndex));
      expect(
        indexSql[AppDatabase.noteVersionsIndex],
        contains('note_id, saved_at'),
      );
    },
  );
}

void _writeV1Database(File file) {
  final Database sqlite = sqlite3.open(file.path);
  try {
    sqlite.execute('PRAGMA foreign_keys = ON');
    sqlite.execute(_v1Notes);
    sqlite.execute(_v1Tags);
    sqlite.execute(_v1NoteTags);
    sqlite.execute(_v1AppMeta);
    sqlite.execute('''
CREATE VIRTUAL TABLE notes_fts USING fts5(
  title,
  body,
  tags,
  tokenize = "unicode61 remove_diacritics 2"
)''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_insert AFTER INSERT ON notes
WHEN new.deleted_at IS NULL
BEGIN
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags FROM notes n WHERE n.id = new.id;
END''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_update AFTER UPDATE ON notes
BEGIN
  DELETE FROM notes_fts WHERE rowid = old.rowid;
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.id = new.id AND n.deleted_at IS NULL;
END''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_delete AFTER DELETE ON notes
BEGIN
  DELETE FROM notes_fts WHERE rowid = old.rowid;
END''');
    for (final String event in <String>['INSERT', 'UPDATE', 'DELETE']) {
      final String suffix = event.toLowerCase();
      final String noteRef = event == 'DELETE' ? 'old.note_id' : 'new.note_id';
      sqlite.execute('''
CREATE TRIGGER note_tags_fts_$suffix AFTER $event ON note_tags
BEGIN
  DELETE FROM notes_fts
   WHERE rowid = (SELECT rowid FROM notes WHERE id = $noteRef);
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.id = $noteRef AND n.deleted_at IS NULL;
END''');
      sqlite.execute('''
CREATE TRIGGER tags_fts_$suffix AFTER $event ON tags
BEGIN
  DELETE FROM notes_fts
   WHERE rowid IN (
     SELECT n.rowid FROM notes n
       JOIN note_tags nt ON nt.note_id = n.id
      WHERE nt.tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
   );
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.deleted_at IS NULL
     AND n.id IN (
       SELECT note_id FROM note_tags
        WHERE tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
     );
END''');
    }

    const int created = 1797499800; // 2026-12-17 09:30 UTC
    sqlite.execute('''
INSERT INTO notes (id, title, body, pinned, created_at, updated_at, deleted_at)
VALUES
  ('note_migrated', 'Migrated note', 'kanji body', 0, $created, $created, NULL),
  ('note_pinned', 'Pinned kanji', 'still live', 1, $created, $created, NULL),
  ('note_deleted', 'Deleted later', 'gone', 0, $created, $created, $created);
''');
    sqlite.execute('''
INSERT INTO tags (id, name, normalized_name, created_at, updated_at, deleted_at)
VALUES ('tag_study', 'Study', 'study', $created, $created, NULL);
''');
    sqlite.execute('''
INSERT INTO note_tags (note_id, tag_id, created_at, updated_at, deleted_at)
VALUES
  ('note_migrated', 'tag_study', $created, $created, NULL),
  ('note_pinned', 'tag_study', $created, $created, NULL);
''');
    sqlite.execute(
      "INSERT INTO app_meta (key, value) VALUES ('seeded.v1', 'true');",
    );
    sqlite.execute('PRAGMA user_version = 1');
  } finally {
    sqlite.close();
  }
}

void _writeV2Database(File file) {
  final Database sqlite = sqlite3.open(file.path);
  try {
    sqlite.execute('PRAGMA foreign_keys = ON');
    sqlite.execute(_v2Notes);
    sqlite.execute(_v2Tags);
    sqlite.execute(_v1NoteTags);
    sqlite.execute(_v1AppMeta);
    sqlite.execute(
      'CREATE INDEX notes_deleted_at_pinned_updated_at '
      'ON notes (deleted_at, pinned, updated_at)',
    );
    sqlite.execute(
      'CREATE INDEX note_tags_tag_id_deleted_at '
      'ON note_tags (tag_id, deleted_at)',
    );
    sqlite.execute('''
CREATE VIRTUAL TABLE notes_fts USING fts5(
  title,
  body,
  tags,
  tokenize = "unicode61 remove_diacritics 2"
)''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_insert AFTER INSERT ON notes
WHEN new.deleted_at IS NULL
BEGIN
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags FROM notes n WHERE n.id = new.id;
END''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_update AFTER UPDATE ON notes
BEGIN
  DELETE FROM notes_fts WHERE rowid = old.rowid;
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.id = new.id AND n.deleted_at IS NULL;
END''');
    sqlite.execute('''
CREATE TRIGGER notes_fts_delete AFTER DELETE ON notes
BEGIN
  DELETE FROM notes_fts WHERE rowid = old.rowid;
END''');
    for (final String event in <String>['INSERT', 'UPDATE', 'DELETE']) {
      final String suffix = event.toLowerCase();
      final String noteRef = event == 'DELETE' ? 'old.note_id' : 'new.note_id';
      sqlite.execute('''
CREATE TRIGGER note_tags_fts_$suffix AFTER $event ON note_tags
BEGIN
  DELETE FROM notes_fts
   WHERE rowid = (SELECT rowid FROM notes WHERE id = $noteRef);
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.id = $noteRef AND n.deleted_at IS NULL;
END''');
      sqlite.execute('''
CREATE TRIGGER tags_fts_$suffix AFTER $event ON tags
BEGIN
  DELETE FROM notes_fts
   WHERE rowid IN (
     SELECT n.rowid FROM notes n
       JOIN note_tags nt ON nt.note_id = n.id
      WHERE nt.tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
   );
  INSERT INTO notes_fts(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $_liveTags
    FROM notes n
   WHERE n.deleted_at IS NULL
     AND n.id IN (
       SELECT note_id FROM note_tags
        WHERE tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
     );
END''');
    }

    const int created = 1797499800; // 2026-12-17 09:30 UTC
    const int later = 1797845400; // 2026-12-21 09:30 UTC
    sqlite.execute('''
INSERT INTO notes (id, title, body, pinned, created_at, updated_at, deleted_at, revision)
VALUES
  ('note_edited', 'Edited twice', 'kanji body, edited', 0, $created, $later, NULL, 3),
  ('note_pinned', 'Pinned kanji', 'still live', 1, $created, $created, NULL, 1),
  ('note_deleted', 'Deleted later', 'gone', 0, $created, $later, $later, 2);
''');
    sqlite.execute('''
INSERT INTO tags (id, name, normalized_name, created_at, updated_at, deleted_at, revision)
VALUES
  ('tag_study', 'Study', 'study', $created, $later, NULL, 2),
  ('tag_old', 'Old', 'old', $created, $later, $later, 2);
''');
    sqlite.execute('''
INSERT INTO note_tags (note_id, tag_id, created_at, updated_at, deleted_at)
VALUES
  ('note_edited', 'tag_study', $created, $created, NULL),
  ('note_pinned', 'tag_study', $created, $created, NULL),
  ('note_edited', 'tag_old', $created, $later, $later);
''');
    sqlite.execute(
      "INSERT INTO app_meta (key, value) VALUES ('seeded.v1', 'true');",
    );
    sqlite.execute('PRAGMA user_version = 2');
  } finally {
    sqlite.close();
  }
}

/// Schema 3 as shipped on 24 December 2026: schema 2 plus `note_drafts`.
void _writeV3Database(File file) {
  _writeV2Database(file);
  final Database sqlite = sqlite3.open(file.path);
  try {
    sqlite.execute('PRAGMA foreign_keys = ON');
    sqlite.execute('''
CREATE TABLE "note_drafts" ("draft_key" TEXT NOT NULL, "title" TEXT NOT NULL DEFAULT '', "body" TEXT NOT NULL DEFAULT '', "tag_names" TEXT NOT NULL DEFAULT '[]', "pinned" INTEGER NOT NULL DEFAULT 0 CHECK ("pinned" IN (0, 1)), "base_revision" INTEGER NULL, "updated_at" INTEGER NOT NULL, PRIMARY KEY ("draft_key"));
''');
    const int later = 1797845400; // 2026-12-21 09:30 UTC
    sqlite.execute('''
INSERT INTO note_drafts (draft_key, title, body, tag_names, pinned, base_revision, updated_at)
VALUES ('note_edited', 'Draft from v3', 'still writing', '["Study"]', 0, 3, $later);
''');
    sqlite.execute('PRAGMA user_version = 3');
  } finally {
    sqlite.close();
  }
}

/// Schema 4 as shipped on 28 December 2026: schema 3 plus `recent_searches`.
void _writeV4Database(File file) {
  _writeV3Database(file);
  final Database sqlite = sqlite3.open(file.path);
  try {
    sqlite.execute('PRAGMA foreign_keys = ON');
    sqlite.execute(
      'CREATE TABLE "recent_searches" ("normalized_query" TEXT NOT NULL, "query_text" TEXT NOT NULL, "searched_at" INTEGER NOT NULL, PRIMARY KEY ("normalized_query"));',
    );
    sqlite.execute(
      'CREATE INDEX recent_searches_searched_at '
      'ON recent_searches (searched_at)',
    );
    const int searched = 1798449000; // 2026-12-28 09:10 UTC
    sqlite.execute(
      'INSERT INTO recent_searches (normalized_query, query_text, searched_at) VALUES '
      "('kanji', 'Kanji', $searched), "
      "('kanji practice', 'kanji practice', ${searched + 60});",
    );
    sqlite.execute('PRAGMA user_version = 4');
  } finally {
    sqlite.close();
  }
}
