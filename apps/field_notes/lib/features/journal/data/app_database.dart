import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Notes. Every row keeps a stable text id, created and updated timestamps,
/// a monotonic [revision], and a nullable [deletedAt]. A delete stamps
/// [deletedAt] instead of removing the row, so the row stays a tombstone that
/// a later sync can send to other devices. Every query that feeds the live UI
/// filters on `deleted_at IS NULL`.
@DataClassName('NoteRow')
class Notes extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant<String>(''))();
  BoolColumn get pinned => boolean().withDefault(const Constant<bool>(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Starts at 1 and increases on every mutation, so a later sync can tell
  /// which copy of a row is newer even when clocks disagree.
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Tags. Same stable id, timestamps, tombstone, and [revision] columns as
/// [Notes].
@DataClassName('TagRow')
class Tags extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Lower-cased, trimmed name used to find a tag without caring about case.
  TextColumn get normalizedName => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Starts at 1 and increases on every mutation.
  IntColumn get revision => integer().withDefault(const Constant<int>(1))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Which tags a note carries. A link is its own row with its own timestamps
/// and tombstone, so removing a tag from a note can sync as a change rather
/// than as a missing row.
@DataClassName('NoteTagRow')
class NoteTags extends Table {
  TextColumn get noteId => text().references(Notes, #id)();
  TextColumn get tagId => text().references(Tags, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{noteId, tagId};
}

/// Unsaved editor content, kept so a killed app does not lose writing.
///
/// One row per editor: [draftKey] is the note id when editing, `new` for a
/// blank new note, and `new:<tagId>` for a new note started from a tag.
/// [tagNames] is a JSON array of tag names, including text still typed in the
/// tag field. [baseRevision] is the note's revision when the editor opened, so
/// a draft can tell whether the note changed underneath it.
@DataClassName('NoteDraftRow')
class NoteDrafts extends Table {
  TextColumn get draftKey => text()();
  TextColumn get title => text().withDefault(const Constant<String>(''))();
  TextColumn get body => text().withDefault(const Constant<String>(''))();
  TextColumn get tagNames => text().withDefault(const Constant<String>('[]'))();
  BoolColumn get pinned => boolean().withDefault(const Constant<bool>(false))();
  IntColumn get baseRevision => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{draftKey};
}

/// A snapshot of a note's content from before an edit or a restore.
///
/// [noteRevision] is the revision the note had while it held this content.
/// [tagNames] is a JSON array of the note's live tag names at snapshot time,
/// stored by name so a version still reads correctly after a tag is renamed,
/// merged, or deleted. [savedAt] is when the snapshot was taken, which is
/// when the edit that replaced this content was saved.
@DataClassName('NoteVersionRow')
class NoteVersions extends Table {
  TextColumn get id => text()();
  TextColumn get noteId => text().references(Notes, #id)();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant<String>(''))();
  BoolColumn get pinned => boolean().withDefault(const Constant<bool>(false))();
  TextColumn get tagNames => text().withDefault(const Constant<String>('[]'))();
  IntColumn get noteRevision => integer()();
  DateTimeColumn get savedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Small key/value table for flags such as "sample notes already seeded".
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{key};
}

/// Recent full-text searches, kept so the Search screen can offer them again.
///
/// [normalizedQuery] is the lower-cased, collapsed-whitespace key, so
/// repeating a search updates the same row. [queryText] is the trimmed query
/// as last typed. [searchedAt] orders the list, most recent first.
@DataClassName('RecentSearchRow')
class RecentSearches extends Table {
  TextColumn get normalizedQuery => text()();
  TextColumn get queryText => text()();
  DateTimeColumn get searchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{normalizedQuery};
}

/// Local SQLite database, the source of truth for notes and tags.
///
/// Schema history: version 2 (21 December 2026) added `revision` and list
/// indexes; version 3 (24 December 2026) added [noteDrafts] for unsaved
/// editor drafts; version 4 (28 December 2026) added [recentSearches] for
/// persisted search history; version 5 (31 December 2026) added
/// [noteVersions] for note version history.
///
/// The FTS5 index `notes_fts` is a virtual table created in [migration]. It
/// is kept in step with [notes], [tags], and [noteTags] by triggers, so no
/// write path can forget to update it.
@DriftDatabase(
  tables: <Type>[
    Notes,
    Tags,
    NoteTags,
    AppMeta,
    NoteDrafts,
    RecentSearches,
    NoteVersions,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Opens `field_notes.sqlite` in the app documents directory.
  AppDatabase.open() : super(driftDatabase(name: 'field_notes'));

  static const String ftsTable = 'notes_fts';

  static const String notesListIndex = 'notes_deleted_at_pinned_updated_at';
  static const String noteTagsTagIndex = 'note_tags_tag_id_deleted_at';
  static const String recentSearchesIndex = 'recent_searches_searched_at';
  static const String noteVersionsIndex = 'note_versions_note_id_saved_at';

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _createSearchIndex();
      await _createIndexes();
      await _createRecentSearchIndex();
      await _createNoteVersionIndex();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.addColumn(notes, notes.revision);
        await m.addColumn(tags, tags.revision);
        await _createIndexes();
      }
      if (from < 3) {
        await m.createTable(noteDrafts);
      }
      if (from < 4) {
        await m.createTable(recentSearches);
        await _createRecentSearchIndex();
      }
      if (from < 5) {
        await m.createTable(noteVersions);
        await _createNoteVersionIndex();
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// List and tag-filter queries read these columns together.
  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS $notesListIndex '
      'ON notes (deleted_at, pinned, updated_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS $noteTagsTagIndex '
      'ON note_tags (tag_id, deleted_at)',
    );
  }

  /// Recent searches are listed newest first.
  Future<void> _createRecentSearchIndex() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS $recentSearchesIndex '
      'ON recent_searches (searched_at)',
    );
  }

  /// Version history is listed per note, newest first.
  Future<void> _createNoteVersionIndex() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS $noteVersionsIndex '
      'ON note_versions (note_id, saved_at)',
    );
  }

  /// Creates the FTS5 index and the triggers that keep it current.
  ///
  /// Each index row is keyed by the note's rowid. `title`, `body`, and `tags`
  /// are indexed; `tags` holds the live tag names of the note, separated by
  /// spaces. Soft-deleted notes are removed from the index, and restoring one
  /// puts it back.
  Future<void> _createSearchIndex() async {
    await customStatement('''
CREATE VIRTUAL TABLE $ftsTable USING fts5(
  title,
  body,
  tags,
  tokenize = "unicode61 remove_diacritics 2"
)''');

    const String liveTags = '''
(SELECT coalesce(group_concat(t.name, ' '), '')
   FROM note_tags nt
   JOIN tags t ON t.id = nt.tag_id
  WHERE nt.note_id = n.id
    AND nt.deleted_at IS NULL
    AND t.deleted_at IS NULL)''';

    await customStatement('''
CREATE TRIGGER notes_fts_insert AFTER INSERT ON notes
WHEN new.deleted_at IS NULL
BEGIN
  INSERT INTO $ftsTable(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $liveTags FROM notes n WHERE n.id = new.id;
END''');

    await customStatement('''
CREATE TRIGGER notes_fts_update AFTER UPDATE ON notes
BEGIN
  DELETE FROM $ftsTable WHERE rowid = old.rowid;
  INSERT INTO $ftsTable(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $liveTags
    FROM notes n
   WHERE n.id = new.id AND n.deleted_at IS NULL;
END''');

    await customStatement('''
CREATE TRIGGER notes_fts_delete AFTER DELETE ON notes
BEGIN
  DELETE FROM $ftsTable WHERE rowid = old.rowid;
END''');

    for (final String event in <String>['INSERT', 'UPDATE', 'DELETE']) {
      final String suffix = event.toLowerCase();
      final String noteRef = event == 'DELETE' ? 'old.note_id' : 'new.note_id';
      await customStatement('''
CREATE TRIGGER note_tags_fts_$suffix AFTER $event ON note_tags
BEGIN
  DELETE FROM $ftsTable
   WHERE rowid = (SELECT rowid FROM notes WHERE id = $noteRef);
  INSERT INTO $ftsTable(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $liveTags
    FROM notes n
   WHERE n.id = $noteRef AND n.deleted_at IS NULL;
END''');
      // Renaming or deleting a tag changes the tags text of every note that
      // carries it.
      await customStatement('''
CREATE TRIGGER tags_fts_$suffix AFTER $event ON tags
BEGIN
  DELETE FROM $ftsTable
   WHERE rowid IN (
     SELECT n.rowid FROM notes n
       JOIN note_tags nt ON nt.note_id = n.id
      WHERE nt.tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
   );
  INSERT INTO $ftsTable(rowid, title, body, tags)
  SELECT n.rowid, n.title, n.body, $liveTags
    FROM notes n
   WHERE n.deleted_at IS NULL
     AND n.id IN (
       SELECT note_id FROM note_tags
        WHERE tag_id = ${event == 'DELETE' ? 'old.id' : 'new.id'}
     );
END''');
    }
  }
}
