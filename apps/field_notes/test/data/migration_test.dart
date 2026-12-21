import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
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
    'migrates a real v1 database to v2 without losing notes, tags, or search',
    () async {
      _writeV1Database(dbFile);

      final AppDatabase db = AppDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);
      final DriftJournalRepository repo = DriftJournalRepository(
        db,
        clock: () => DateTime.utc(2026, 12, 21, 10),
      );

      expect(db.schemaVersion, 2);
      final QueryRow version = await db
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.first, 2);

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
          .customSelect(
            "SELECT value FROM app_meta WHERE key = 'seeded.v1'",
          )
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
    sqlite.execute(
      '''
INSERT INTO notes (id, title, body, pinned, created_at, updated_at, deleted_at)
VALUES
  ('note_migrated', 'Migrated note', 'kanji body', 0, $created, $created, NULL),
  ('note_pinned', 'Pinned kanji', 'still live', 1, $created, $created, NULL),
  ('note_deleted', 'Deleted later', 'gone', 0, $created, $created, $created);
''',
    );
    sqlite.execute(
      '''
INSERT INTO tags (id, name, normalized_name, created_at, updated_at, deleted_at)
VALUES ('tag_study', 'Study', 'study', $created, $created, NULL);
''',
    );
    sqlite.execute(
      '''
INSERT INTO note_tags (note_id, tag_id, created_at, updated_at, deleted_at)
VALUES
  ('note_migrated', 'tag_study', $created, $created, NULL),
  ('note_pinned', 'tag_study', $created, $created, NULL);
''',
    );
    sqlite.execute(
      "INSERT INTO app_meta (key, value) VALUES ('seeded.v1', 'true');",
    );
    sqlite.execute('PRAGMA user_version = 1');
  } finally {
    sqlite.close();
  }
}
