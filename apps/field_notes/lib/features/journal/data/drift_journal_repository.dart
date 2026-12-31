import 'package:drift/drift.dart';

import '../../../app/id_generator.dart';
import '../domain/editor_draft.dart';
import '../domain/journal_backup.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_sort.dart';
import '../domain/note_version.dart';
import '../domain/recent_search.dart';
import '../domain/search_hit.dart';
import '../domain/search_query.dart';
import '../domain/validation.dart';
import 'app_database.dart';
import 'journal_repository.dart';
import 'sample_notes.dart';

/// [JournalRepository] backed by the Drift [AppDatabase].
///
/// Deletes are soft: rows get a `deleted_at` stamp and stay as tombstones.
/// Tag links work the same way, so re-adding a tag revives its old link row.
class DriftJournalRepository implements JournalRepository {
  DriftJournalRepository(
    this._db, {
    DateTime Function()? clock,
    IdGenerator? ids,
  }) : _clock = clock ?? DateTime.now,
       _ids = ids ?? IdGenerator();

  static const String seededKey = 'seeded.v1';

  final AppDatabase _db;
  final DateTime Function() _clock;
  final IdGenerator _ids;

  Set<ResultSetImplementation> get _allTables => <ResultSetImplementation>{
    _db.notes,
    _db.tags,
    _db.noteTags,
  };

  // ---------------------------------------------------------------- notes

  @override
  Stream<List<Note>> watchNotes({
    NoteSort sort = NoteSort.updated,
    String? tagId,
  }) {
    final String order = switch (sort) {
      NoteSort.updated => 'n.updated_at DESC, n.created_at DESC',
      NoteSort.created => 'n.created_at DESC',
      NoteSort.title => 'n.title COLLATE NOCASE ASC, n.updated_at DESC',
    };
    final String tagClause = tagId == null
        ? ''
        : '''
  AND EXISTS (
    SELECT 1 FROM note_tags f
     WHERE f.note_id = n.id AND f.tag_id = ? AND f.deleted_at IS NULL
  )''';
    return _db
        .customSelect(
          '''
SELECT n.* FROM notes n
 WHERE n.deleted_at IS NULL$tagClause
 ORDER BY n.pinned DESC, $order''',
          variables: <Variable<Object>>[
            if (tagId != null) Variable<String>(tagId),
          ],
          readsFrom: _allTables,
        )
        .watch()
        .asyncMap(_withTags);
  }

  @override
  Stream<List<Note>> watchDeletedNotes() {
    return _db
        .customSelect('''
SELECT n.* FROM notes n
 WHERE n.deleted_at IS NOT NULL
 ORDER BY n.deleted_at DESC, n.updated_at DESC''', readsFrom: _allTables)
        .watch()
        .asyncMap(_withTags);
  }

  @override
  Stream<Note?> watchNote(String id) {
    return _db
        .customSelect(
          'SELECT n.* FROM notes n WHERE n.id = ? AND n.deleted_at IS NULL',
          variables: <Variable<Object>>[Variable<String>(id)],
          readsFrom: _allTables,
        )
        .watch()
        .asyncMap((List<QueryRow> rows) async {
          final List<Note> notes = await _withTags(rows);
          return notes.isEmpty ? null : notes.first;
        });
  }

  @override
  Future<Note?> findNote(String id) async {
    final List<QueryRow> rows = await _db
        .customSelect(
          'SELECT n.* FROM notes n WHERE n.id = ? AND n.deleted_at IS NULL',
          variables: <Variable<Object>>[Variable<String>(id)],
        )
        .get();
    final List<Note> notes = await _withTags(rows);
    return notes.isEmpty ? null : notes.first;
  }

  @override
  Future<String> createNote(NoteDraft draft) async {
    _checkDraft(draft);
    final String id = _ids.next('note');
    final DateTime now = _clock();
    await _db.transaction(() async {
      await _db
          .into(_db.notes)
          .insert(
            NotesCompanion.insert(
              id: id,
              title: draft.title.trim(),
              body: Value<String>(draft.body.trim()),
              pinned: Value<bool>(draft.pinned),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _setNoteTags(id, draft.tagNames, now);
    });
    return id;
  }

  @override
  Future<void> updateNote(String id, NoteDraft draft) async {
    _checkDraft(draft);
    final DateTime now = _clock();
    await _db.transaction(() async {
      final NoteRow? current =
          await (_db.select(_db.notes)..where(
                ($NotesTable n) => n.id.equals(id) & n.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (current == null) {
        throw StateError('Note not found.');
      }
      if (await _contentChanges(
        current,
        title: draft.title.trim(),
        body: draft.body.trim(),
        pinned: draft.pinned,
        tagNames: draft.tagNames,
      )) {
        await _snapshotNote(current, now);
      }
      final int changed =
          await (_db.update(_db.notes)..where(
                ($NotesTable n) => n.id.equals(id) & n.deletedAt.isNull(),
              ))
              .write(
                NotesCompanion(
                  title: Value<String>(draft.title.trim()),
                  body: Value<String>(draft.body.trim()),
                  pinned: Value<bool>(draft.pinned),
                  updatedAt: Value<DateTime>(now),
                  revision: Value<int>(current.revision + 1),
                ),
              );
      if (changed == 0) {
        throw StateError('Note not found.');
      }
      await _setNoteTags(id, draft.tagNames, now);
    });
  }

  @override
  @override
  Future<void> setPinned(String id, bool pinned) async {
    await _db.transaction(() async {
      final NoteRow? row =
          await (_db.select(_db.notes)..where(
                ($NotesTable n) => n.id.equals(id) & n.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (row == null) {
        return;
      }
      final DateTime now = _clock();
      if (row.pinned != pinned) {
        await _snapshotNote(row, now);
      }
      await (_db.update(
        _db.notes,
      )..where(($NotesTable n) => n.id.equals(id))).write(
        NotesCompanion(
          pinned: Value<bool>(pinned),
          updatedAt: Value<DateTime>(now),
          revision: Value<int>(row.revision + 1),
        ),
      );
    });
  }

  @override
  Future<void> deleteNote(String id) async {
    await clearDraft(id);
    await _mutateLiveNote(
      id,
      (NoteRow row, DateTime now) => NotesCompanion(
        deletedAt: Value<DateTime?>(now),
        revision: Value<int>(row.revision + 1),
      ),
    );
  }

  @override
  Future<void> restoreNote(String id) async {
    final NoteRow? row =
        await (_db.select(_db.notes)..where(
              ($NotesTable n) => n.id.equals(id) & n.deletedAt.isNotNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      return;
    }
    await (_db.update(
      _db.notes,
    )..where(($NotesTable n) => n.id.equals(id))).write(
      NotesCompanion(
        deletedAt: const Value<DateTime?>(null),
        revision: Value<int>(row.revision + 1),
      ),
    );
  }

  @override
  Future<void> permanentlyDeleteNote(String id) async {
    await _db.transaction(() async {
      await _purgeNotes(<String>[id]);
      await clearDraft(id);
    });
  }

  @override
  Future<void> purgeDeletedNotes() async {
    await _db.transaction(() async {
      final List<NoteRow> deleted = await (_db.select(
        _db.notes,
      )..where(($NotesTable n) => n.deletedAt.isNotNull())).get();
      final List<String> ids = <String>[
        for (final NoteRow row in deleted) row.id,
      ];
      await _purgeNotes(ids);
      if (ids.isNotEmpty) {
        await (_db.delete(
          _db.noteDrafts,
        )..where(($NoteDraftsTable d) => d.draftKey.isIn(ids))).go();
      }
    });
  }

  /// Hard-deletes tombstoned notes and their tag links. Live notes are
  /// skipped so a mistaken id cannot remove a journal entry.
  Future<void> _purgeNotes(List<String> ids) async {
    if (ids.isEmpty) {
      return;
    }
    final List<NoteRow> tombstones =
        await (_db.select(_db.notes)..where(
              ($NotesTable n) => n.id.isIn(ids) & n.deletedAt.isNotNull(),
            ))
            .get();
    if (tombstones.isEmpty) {
      return;
    }
    final List<String> doomed = <String>[
      for (final NoteRow row in tombstones) row.id,
    ];
    await (_db.delete(
      _db.noteVersions,
    )..where(($NoteVersionsTable v) => v.noteId.isIn(doomed))).go();
    await (_db.delete(
      _db.noteTags,
    )..where(($NoteTagsTable nt) => nt.noteId.isIn(doomed))).go();
    await (_db.delete(_db.notes)..where(
          ($NotesTable n) => n.id.isIn(doomed) & n.deletedAt.isNotNull(),
        ))
        .go();
  }

  Future<void> _mutateLiveNote(
    String id,
    NotesCompanion Function(NoteRow row, DateTime now) write,
  ) async {
    final NoteRow? row =
        await (_db.select(
              _db.notes,
            )..where(($NotesTable n) => n.id.equals(id) & n.deletedAt.isNull()))
            .getSingleOrNull();
    if (row == null) {
      return;
    }
    await (_db.update(
      _db.notes,
    )..where(($NotesTable n) => n.id.equals(id))).write(write(row, _clock()));
  }

  // --------------------------------------------------------------- search

  @override
  Stream<List<SearchHit>> watchSearch(String query, {String? tagId}) {
    final String? match = SearchQuery.toFts(query);
    if (match == null) {
      return Stream<List<SearchHit>>.value(const <SearchHit>[]);
    }
    final String tagClause = tagId == null
        ? ''
        : '''
  AND EXISTS (
    SELECT 1 FROM note_tags f
     WHERE f.note_id = n.id AND f.tag_id = ? AND f.deleted_at IS NULL
  )''';
    return _db
        .customSelect(
          '''
SELECT n.*,
       highlight(${AppDatabase.ftsTable}, 0, ?, ?) AS hl_title,
       snippet(${AppDatabase.ftsTable}, 1, ?, ?, '…', 18) AS hl_body
  FROM ${AppDatabase.ftsTable}
  JOIN notes n ON n.rowid = ${AppDatabase.ftsTable}.rowid
 WHERE ${AppDatabase.ftsTable} MATCH ?
   AND n.deleted_at IS NULL$tagClause
 ORDER BY bm25(${AppDatabase.ftsTable}, 4.0, 1.0, 2.0), n.updated_at DESC''',
          variables: <Variable<Object>>[
            const Variable<String>(highlightStart),
            const Variable<String>(highlightEnd),
            const Variable<String>(highlightStart),
            const Variable<String>(highlightEnd),
            Variable<String>(match),
            if (tagId != null) Variable<String>(tagId),
          ],
          readsFrom: _allTables,
        )
        .watch()
        .asyncMap((List<QueryRow> rows) async {
          final List<Note> notes = await _withTags(rows);
          return <SearchHit>[
            for (var i = 0; i < rows.length; i++)
              SearchHit(
                note: notes[i],
                title: parseHighlights(rows[i].read<String>('hl_title')),
                snippet: _snippet(rows[i].read<String>('hl_body'), notes[i]),
              ),
          ];
        });
  }

  /// The body excerpt. When only the title or tags matched, SQLite returns
  /// the start of the body without markers, which is still a useful preview.
  List<TextSegment> _snippet(String marked, Note note) {
    if (marked.trim().isEmpty) {
      return <TextSegment>[TextSegment(note.preview)];
    }
    return parseHighlights(marked.replaceAll('\n', ' '));
  }

  @override
  Stream<List<RecentSearch>> watchRecentSearches({int limit = 8}) {
    final int cap = limit < 1 ? 1 : limit;
    return (_db.select(_db.recentSearches)
          ..orderBy(<OrderClauseGenerator<$RecentSearchesTable>>[
            ($RecentSearchesTable r) => OrderingTerm.desc(r.searchedAt),
            ($RecentSearchesTable r) => OrderingTerm.desc(r.normalizedQuery),
          ])
          ..limit(cap))
        .watch()
        .map(
          (List<RecentSearchRow> rows) => <RecentSearch>[
            for (final RecentSearchRow row in rows)
              RecentSearch(
                normalizedQuery: row.normalizedQuery,
                queryText: row.queryText,
                searchedAt: row.searchedAt,
              ),
          ],
        );
  }

  @override
  Future<void> recordRecentSearch(String query) async {
    final String text = RecentSearch.normalize(query);
    if (text.isEmpty) {
      return;
    }
    final String key = RecentSearch.key(text);
    final DateTime now = _clock();
    await _db.transaction(() async {
      await _db
          .into(_db.recentSearches)
          .insertOnConflictUpdate(
            RecentSearchesCompanion.insert(
              normalizedQuery: key,
              queryText: text,
              searchedAt: now,
            ),
          );
      final List<RecentSearchRow> extras =
          await (_db.select(_db.recentSearches)
                ..orderBy(<OrderClauseGenerator<$RecentSearchesTable>>[
                  ($RecentSearchesTable r) => OrderingTerm.desc(r.searchedAt),
                  ($RecentSearchesTable r) =>
                      OrderingTerm.desc(r.normalizedQuery),
                ])
                ..limit(1000, offset: RecentSearch.maxStored))
              .get();
      if (extras.isEmpty) {
        return;
      }
      await (_db.delete(_db.recentSearches)..where(
            ($RecentSearchesTable r) => r.normalizedQuery.isIn(<String>[
              for (final RecentSearchRow row in extras) row.normalizedQuery,
            ]),
          ))
          .go();
    });
  }

  @override
  Future<void> deleteRecentSearch(String normalizedQuery) async {
    final String key = RecentSearch.key(normalizedQuery);
    if (key.isEmpty) {
      return;
    }
    await (_db.delete(
      _db.recentSearches,
    )..where(($RecentSearchesTable r) => r.normalizedQuery.equals(key))).go();
  }

  @override
  Future<void> clearRecentSearches() async {
    await _db.delete(_db.recentSearches).go();
  }

  @override
  Future<int> rebuildSearchIndex() {
    return _db.transaction(() async {
      await _rebuildSearchIndex();
      // customStatement does not mark Drift tables dirty, so search streams
      // would otherwise keep showing results from before the rebuild.
      _db.markTablesUpdated(<TableInfo<Table, Object?>>{
        _db.notes,
        _db.tags,
        _db.noteTags,
      });
      final QueryRow row = await _db
          .customSelect(
            'SELECT count(*) AS c FROM notes WHERE deleted_at IS NULL',
          )
          .getSingle();
      return row.read<int>('c');
    });
  }

  @override
  int get schemaVersion => _db.schemaVersion;

  // ----------------------------------------------------------------- tags

  @override
  Stream<List<TagWithCount>> watchTags() {
    return _db
        .customSelect('''
SELECT t.id, t.name, t.revision,
       (SELECT count(*) FROM note_tags nt
          JOIN notes n ON n.id = nt.note_id
         WHERE nt.tag_id = t.id
           AND nt.deleted_at IS NULL
           AND n.deleted_at IS NULL) AS note_count
  FROM tags t
 WHERE t.deleted_at IS NULL
 ORDER BY t.name COLLATE NOCASE ASC''', readsFrom: _allTables)
        .watch()
        .map(
          (List<QueryRow> rows) => <TagWithCount>[
            for (final QueryRow row in rows)
              TagWithCount(
                tag: Tag(
                  id: row.read<String>('id'),
                  name: row.read<String>('name'),
                  revision: row.read<int>('revision'),
                ),
                noteCount: row.read<int>('note_count'),
              ),
          ],
        );
  }

  @override
  Stream<Tag?> watchTag(String id) {
    return (_db.select(_db.tags)
          ..where(($TagsTable t) => t.id.equals(id) & t.deletedAt.isNull()))
        .watchSingleOrNull()
        .map(
          (TagRow? row) => row == null
              ? null
              : Tag(id: row.id, name: row.name, revision: row.revision),
        );
  }

  @override
  Future<void> renameTag(String id, String name) async {
    final String? error = TagName.validate(name);
    if (error != null) {
      throw ArgumentError(error);
    }
    final String clean = TagName.normalize(name);
    final String key = TagName.key(clean);
    final DateTime now = _clock();
    await _db.transaction(() async {
      final TagRow? current =
          await (_db.select(_db.tags)..where(
                ($TagsTable t) => t.id.equals(id) & t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (current == null) {
        throw StateError('Tag not found.');
      }
      final TagRow? other =
          await (_db.select(_db.tags)..where(
                ($TagsTable t) =>
                    t.normalizedName.equals(key) &
                    t.deletedAt.isNull() &
                    t.id.equals(id).not(),
              ))
              .getSingleOrNull();
      if (other == null) {
        await (_db.update(
          _db.tags,
        )..where(($TagsTable t) => t.id.equals(id))).write(
          TagsCompanion(
            name: Value<String>(clean),
            normalizedName: Value<String>(key),
            updatedAt: Value<DateTime>(now),
            revision: Value<int>(current.revision + 1),
          ),
        );
        return;
      }
      // Merge into the tag that already has this name.
      final List<NoteTagRow> links = await (_db.select(
        _db.noteTags,
      )..where(($NoteTagsTable nt) => nt.tagId.equals(id))).get();
      for (final NoteTagRow link in links) {
        if (link.deletedAt != null) {
          continue;
        }
        await _link(link.noteId, other.id, now);
      }
      await (_db.update(
        _db.tags,
      )..where(($TagsTable t) => t.id.equals(other.id))).write(
        TagsCompanion(
          updatedAt: Value<DateTime>(now),
          revision: Value<int>(other.revision + 1),
        ),
      );
      await _retireTag(id, now, revision: current.revision);
    });
  }

  @override
  Future<void> deleteTag(String id) async {
    await _db.transaction(() async {
      final TagRow? current =
          await (_db.select(_db.tags)..where(
                ($TagsTable t) => t.id.equals(id) & t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (current == null) {
        return;
      }
      await _retireTag(id, _clock(), revision: current.revision);
    });
  }

  Future<void> _retireTag(
    String id,
    DateTime now, {
    required int revision,
  }) async {
    await (_db.update(_db.noteTags)..where(
          ($NoteTagsTable nt) => nt.tagId.equals(id) & nt.deletedAt.isNull(),
        ))
        .write(
          NoteTagsCompanion(
            deletedAt: Value<DateTime?>(now),
            updatedAt: Value<DateTime>(now),
          ),
        );
    await (_db.update(
      _db.tags,
    )..where(($TagsTable t) => t.id.equals(id) & t.deletedAt.isNull())).write(
      TagsCompanion(
        deletedAt: Value<DateTime?>(now),
        updatedAt: Value<DateTime>(now),
        revision: Value<int>(revision + 1),
      ),
    );
  }

  // -------------------------------------------------------------- backups

  @override
  Future<JournalBackup> exportBackup({DateTime? createdAt}) {
    // One transaction, so notes, tags, and links come from the same moment.
    return _db.transaction(() async {
      final List<NoteRow> notes =
          await (_db.select(_db.notes)
                ..orderBy(<OrderClauseGenerator<$NotesTable>>[
                  ($NotesTable n) => OrderingTerm.asc(n.createdAt),
                  ($NotesTable n) => OrderingTerm.asc(n.id),
                ]))
              .get();
      final List<TagRow> tags =
          await (_db.select(_db.tags)
                ..orderBy(<OrderClauseGenerator<$TagsTable>>[
                  ($TagsTable t) => OrderingTerm.asc(t.createdAt),
                  ($TagsTable t) => OrderingTerm.asc(t.id),
                ]))
              .get();
      final List<NoteTagRow> links =
          await (_db.select(_db.noteTags)
                ..orderBy(<OrderClauseGenerator<$NoteTagsTable>>[
                  ($NoteTagsTable l) => OrderingTerm.asc(l.noteId),
                  ($NoteTagsTable l) => OrderingTerm.asc(l.tagId),
                ]))
              .get();
      final List<NoteVersionRow> versions =
          await (_db.select(_db.noteVersions)
                ..orderBy(<OrderClauseGenerator<$NoteVersionsTable>>[
                  ($NoteVersionsTable v) => OrderingTerm.asc(v.noteId),
                  ($NoteVersionsTable v) => OrderingTerm.asc(v.savedAt),
                  ($NoteVersionsTable v) => OrderingTerm.asc(v.rowId),
                ]))
              .get();
      return JournalBackup(
        schemaVersion: _db.schemaVersion,
        createdAt: createdAt ?? _clock(),
        notes: <BackupNote>[
          for (final NoteRow n in notes)
            BackupNote(
              id: n.id,
              title: n.title,
              body: n.body,
              pinned: n.pinned,
              createdAt: n.createdAt,
              updatedAt: n.updatedAt,
              deletedAt: n.deletedAt,
              revision: n.revision,
            ),
        ],
        tags: <BackupTag>[
          for (final TagRow t in tags)
            BackupTag(
              id: t.id,
              name: t.name,
              normalizedName: t.normalizedName,
              createdAt: t.createdAt,
              updatedAt: t.updatedAt,
              deletedAt: t.deletedAt,
              revision: t.revision,
            ),
        ],
        noteTags: <BackupNoteTag>[
          for (final NoteTagRow l in links)
            BackupNoteTag(
              noteId: l.noteId,
              tagId: l.tagId,
              createdAt: l.createdAt,
              updatedAt: l.updatedAt,
              deletedAt: l.deletedAt,
            ),
        ],
        noteVersions: <BackupNoteVersion>[
          for (final NoteVersionRow v in versions)
            BackupNoteVersion(
              id: v.id,
              noteId: v.noteId,
              title: v.title,
              body: v.body,
              pinned: v.pinned,
              tagNames: NoteVersion.decodeTags(v.tagNames),
              noteRevision: v.noteRevision,
              savedAt: v.savedAt,
            ),
        ],
      );
    });
  }

  @override
  Future<void> restoreBackup(JournalBackup backup) async {
    await _db.transaction(() async {
      // Versions reference notes, so they go first.
      await _db.delete(_db.noteVersions).go();
      await _db.delete(_db.noteTags).go();
      await _db.delete(_db.notes).go();
      await _db.delete(_db.tags).go();
      await _db.batch((Batch batch) {
        batch.insertAll(_db.notes, <NotesCompanion>[
          for (final BackupNote n in backup.notes)
            NotesCompanion.insert(
              id: n.id,
              title: n.title,
              body: Value<String>(n.body),
              pinned: Value<bool>(n.pinned),
              createdAt: n.createdAt,
              updatedAt: n.updatedAt,
              deletedAt: Value<DateTime?>(n.deletedAt),
              revision: Value<int>(n.revision),
            ),
        ]);
        batch.insertAll(_db.tags, <TagsCompanion>[
          for (final BackupTag t in backup.tags)
            TagsCompanion.insert(
              id: t.id,
              name: t.name,
              normalizedName: t.normalizedName,
              createdAt: t.createdAt,
              updatedAt: t.updatedAt,
              deletedAt: Value<DateTime?>(t.deletedAt),
              revision: Value<int>(t.revision),
            ),
        ]);
        batch.insertAll(_db.noteTags, <NoteTagsCompanion>[
          for (final BackupNoteTag l in backup.noteTags)
            NoteTagsCompanion.insert(
              noteId: l.noteId,
              tagId: l.tagId,
              createdAt: l.createdAt,
              updatedAt: l.updatedAt,
              deletedAt: Value<DateTime?>(l.deletedAt),
            ),
        ]);
      });
      await _rebuildSearchIndex();
      // The restored journal is the user's, even if it is empty, so the
      // sample notes must not be seeded on the next launch.
      await _db
          .into(_db.appMeta)
          .insertOnConflictUpdate(
            AppMetaCompanion.insert(key: seededKey, value: 'true'),
          );
      // Drafts and recent searches describe the journal from before the restore.
      await _db.delete(_db.noteDrafts).go();
      await _db.delete(_db.recentSearches).go();
      final List<BackupNoteVersion>? versions = backup.noteVersions;
      if (versions != null && versions.isNotEmpty) {
        await _db.batch((Batch batch) {
          batch.insertAll(_db.noteVersions, <NoteVersionsCompanion>[
            for (final BackupNoteVersion v in versions)
              NoteVersionsCompanion.insert(
                id: v.id,
                noteId: v.noteId,
                title: v.title,
                body: Value<String>(v.body),
                pinned: Value<bool>(v.pinned),
                tagNames: Value<String>(NoteVersion.encodeTags(v.tagNames)),
                noteRevision: v.noteRevision,
                savedAt: v.savedAt,
              ),
          ]);
        });
        final Set<String> noteIds = <String>{
          for (final BackupNoteVersion v in versions) v.noteId,
        };
        for (final String noteId in noteIds) {
          await _trimVersions(noteId);
        }
      }
    });
  }

  /// Rebuilds the FTS5 index from the tables, using the same rules as the
  /// triggers: live notes only, with their live tag names.
  ///
  /// The index stores its own copy of the text, so the FTS5 'rebuild' command
  /// would only re-read that copy. Clearing the index and inserting the live
  /// notes again re-reads the notes, tags, and links instead.
  Future<void> _rebuildSearchIndex() async {
    const String fts = AppDatabase.ftsTable;
    await _db.customStatement('DELETE FROM $fts');
    await _db.customStatement('''
INSERT INTO $fts(rowid, title, body, tags)
SELECT n.rowid, n.title, n.body,
       (SELECT coalesce(group_concat(t.name, ' '), '')
          FROM note_tags nt
          JOIN tags t ON t.id = nt.tag_id
         WHERE nt.note_id = n.id
           AND nt.deleted_at IS NULL
           AND t.deleted_at IS NULL)
  FROM notes n
 WHERE n.deleted_at IS NULL''');
  }

  // --------------------------------------------------------------- drafts

  @override
  Future<EditorDraft?> loadDraft(String key) async {
    final NoteDraftRow? row = await (_db.select(
      _db.noteDrafts,
    )..where(($NoteDraftsTable d) => d.draftKey.equals(key))).getSingleOrNull();
    if (row == null) {
      return null;
    }
    return EditorDraft(
      key: row.draftKey,
      title: row.title,
      body: row.body,
      tagNames: EditorDraft.decodeTags(row.tagNames),
      pinned: row.pinned,
      updatedAt: row.updatedAt,
      baseRevision: row.baseRevision,
    );
  }

  @override
  Future<void> saveDraft(EditorDraft draft) async {
    await _db
        .into(_db.noteDrafts)
        .insertOnConflictUpdate(
          NoteDraftsCompanion.insert(
            draftKey: draft.key,
            title: Value<String>(draft.title),
            body: Value<String>(draft.body),
            tagNames: Value<String>(EditorDraft.encodeTags(draft.tagNames)),
            pinned: Value<bool>(draft.pinned),
            baseRevision: Value<int?>(draft.baseRevision),
            updatedAt: draft.updatedAt,
          ),
        );
  }

  @override
  Future<void> clearDraft(String key) async {
    await (_db.delete(
      _db.noteDrafts,
    )..where(($NoteDraftsTable d) => d.draftKey.equals(key))).go();
  }

  // ------------------------------------------------------ version history

  @override
  Stream<List<NoteVersion>> watchNoteVersions(String noteId) {
    return (_db.select(_db.noteVersions)
          ..where(($NoteVersionsTable v) => v.noteId.equals(noteId))
          ..orderBy(<OrderClauseGenerator<$NoteVersionsTable>>[
            ($NoteVersionsTable v) => OrderingTerm.desc(v.savedAt),
            ($NoteVersionsTable v) => OrderingTerm.desc(v.rowId),
          ]))
        .watch()
        .map(
          (List<NoteVersionRow> rows) => <NoteVersion>[
            for (final NoteVersionRow row in rows) _readVersion(row),
          ],
        );
  }

  @override
  Future<NoteVersion?> findNoteVersion(String noteId, String versionId) async {
    final NoteVersionRow? row =
        await (_db.select(_db.noteVersions)..where(
              ($NoteVersionsTable v) =>
                  v.id.equals(versionId) & v.noteId.equals(noteId),
            ))
            .getSingleOrNull();
    return row == null ? null : _readVersion(row);
  }

  @override
  Future<void> restoreNoteVersion(String noteId, String versionId) async {
    await _db.transaction(() async {
      final NoteRow? current =
          await (_db.select(_db.notes)..where(
                ($NotesTable n) => n.id.equals(noteId) & n.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (current == null) {
        throw StateError('Note not found.');
      }
      final NoteVersionRow? version =
          await (_db.select(_db.noteVersions)..where(
                ($NoteVersionsTable v) =>
                    v.id.equals(versionId) & v.noteId.equals(noteId),
              ))
              .getSingleOrNull();
      if (version == null) {
        throw StateError('Version not found.');
      }
      final DateTime now = _clock();
      // Keep what the note holds now, so this restore can be undone.
      await _snapshotNote(current, now);
      await (_db.update(
        _db.notes,
      )..where(($NotesTable n) => n.id.equals(noteId))).write(
        NotesCompanion(
          title: Value<String>(version.title),
          body: Value<String>(version.body),
          pinned: Value<bool>(version.pinned),
          updatedAt: Value<DateTime>(now),
          revision: Value<int>(current.revision + 1),
        ),
      );
      await _setNoteTags(noteId, NoteVersion.decodeTags(version.tagNames), now);
    });
  }

  NoteVersion _readVersion(NoteVersionRow row) {
    return NoteVersion(
      id: row.id,
      noteId: row.noteId,
      title: row.title,
      body: row.body,
      pinned: row.pinned,
      tagNames: List<String>.unmodifiable(NoteVersion.decodeTags(row.tagNames)),
      noteRevision: row.noteRevision,
      savedAt: row.savedAt,
    );
  }

  /// Whether writing [title], [body], [pinned], and [tagNames] would change
  /// the content of [current]. Text is compared as it would be stored
  /// (trimmed), and tags by case-insensitive name, ignoring order.
  Future<bool> _contentChanges(
    NoteRow current, {
    required String title,
    required String body,
    required bool pinned,
    required List<String> tagNames,
  }) async {
    if (current.title != title ||
        current.body != body ||
        current.pinned != pinned) {
      return true;
    }
    final Set<String> before = await _liveTagKeys(current.id);
    final Set<String> after = <String>{
      for (final String name in TagName.dedupe(tagNames)) TagName.key(name),
    };
    return before.length != after.length || !before.containsAll(after);
  }

  Future<Set<String>> _liveTagKeys(String noteId) async {
    final List<QueryRow> rows = await _db
        .customSelect(
          """
SELECT t.normalized_name
  FROM note_tags nt
  JOIN tags t ON t.id = nt.tag_id
 WHERE nt.note_id = ?
   AND nt.deleted_at IS NULL
   AND t.deleted_at IS NULL""",
          variables: <Variable<Object>>[Variable<String>(noteId)],
        )
        .get();
    return <String>{
      for (final QueryRow row in rows) row.read<String>('normalized_name'),
    };
  }

  /// Saves the current content of [note] as a version, then keeps only the
  /// newest [NoteVersion.maxPerNote] versions of that note.
  Future<void> _snapshotNote(NoteRow note, DateTime now) async {
    final List<QueryRow> tagRows = await _db
        .customSelect(
          """
SELECT t.name
  FROM note_tags nt
  JOIN tags t ON t.id = nt.tag_id
 WHERE nt.note_id = ?
   AND nt.deleted_at IS NULL
   AND t.deleted_at IS NULL
 ORDER BY t.name COLLATE NOCASE ASC""",
          variables: <Variable<Object>>[Variable<String>(note.id)],
        )
        .get();
    await _db
        .into(_db.noteVersions)
        .insert(
          NoteVersionsCompanion.insert(
            id: _ids.next('version'),
            noteId: note.id,
            title: note.title,
            body: Value<String>(note.body),
            pinned: Value<bool>(note.pinned),
            tagNames: Value<String>(
              NoteVersion.encodeTags(<String>[
                for (final QueryRow row in tagRows) row.read<String>('name'),
              ]),
            ),
            noteRevision: note.revision,
            savedAt: now,
          ),
        );
    await _trimVersions(note.id);
  }

  Future<void> _trimVersions(String noteId) async {
    final List<NoteVersionRow> extras =
        await (_db.select(_db.noteVersions)
              ..where(($NoteVersionsTable v) => v.noteId.equals(noteId))
              ..orderBy(<OrderClauseGenerator<$NoteVersionsTable>>[
                ($NoteVersionsTable v) => OrderingTerm.desc(v.savedAt),
                ($NoteVersionsTable v) => OrderingTerm.desc(v.rowId),
              ])
              ..limit(1000, offset: NoteVersion.maxPerNote))
            .get();
    if (extras.isEmpty) {
      return;
    }
    await (_db.delete(_db.noteVersions)..where(
          ($NoteVersionsTable v) => v.id.isIn(<String>[
            for (final NoteVersionRow row in extras) row.id,
          ]),
        ))
        .go();
  }

  // ---------------------------------------------------------------- stats

  @override
  Future<JournalStats> stats() => _statsQuery().getSingle().then(_readStats);

  @override
  Stream<JournalStats> watchStats() =>
      _statsQuery().watchSingle().map(_readStats);

  Selectable<QueryRow> _statsQuery() {
    return _db.customSelect(
      '''
SELECT (SELECT count(*) FROM notes WHERE deleted_at IS NULL) AS notes,
       (SELECT count(*) FROM notes WHERE deleted_at IS NOT NULL) AS deleted_notes,
       (SELECT count(*) FROM tags WHERE deleted_at IS NULL) AS tags''',
      readsFrom: _allTables,
    );
  }

  JournalStats _readStats(QueryRow row) {
    return JournalStats(
      noteCount: row.read<int>('notes'),
      deletedNoteCount: row.read<int>('deleted_notes'),
      tagCount: row.read<int>('tags'),
    );
  }

  // -------------------------------------------------------------- seeding

  @override
  Future<void> seedIfFirstLaunch() async {
    await _db.transaction(() async {
      final AppMetaData? seeded = await (_db.select(
        _db.appMeta,
      )..where(($AppMetaTable m) => m.key.equals(seededKey))).getSingleOrNull();
      if (seeded != null) {
        return;
      }
      final DateTime now = _clock();
      for (final SampleNote sample in sampleNotes) {
        final DateTime edited = now.subtract(Duration(days: sample.daysAgo));
        final String id = _ids.next('note');
        await _db
            .into(_db.notes)
            .insert(
              NotesCompanion.insert(
                id: id,
                title: sample.title,
                body: Value<String>(sample.body),
                pinned: Value<bool>(sample.pinned),
                createdAt: edited,
                updatedAt: edited,
              ),
            );
        await _setNoteTags(id, sample.tags, edited);
      }
      await _db
          .into(_db.appMeta)
          .insert(AppMetaCompanion.insert(key: seededKey, value: 'true'));
    });
  }

  // -------------------------------------------------------------- helpers

  void _checkDraft(NoteDraft draft) {
    final String? titleError = NoteTitle.validate(draft.title);
    if (titleError != null) {
      throw ArgumentError(titleError);
    }
    final String? bodyError = NoteBody.validate(draft.body);
    if (bodyError != null) {
      throw ArgumentError(bodyError);
    }
    for (final String name in draft.tagNames) {
      final String? tagError = TagName.validate(name);
      if (tagError != null) {
        throw ArgumentError(tagError);
      }
    }
  }

  /// Makes the note's live tags exactly [names]. Existing tags are reused by
  /// case-insensitive name, a previously deleted tag with that name is
  /// revived, and removed links are tombstoned.
  Future<void> _setNoteTags(
    String noteId,
    List<String> names,
    DateTime now,
  ) async {
    final Set<String> wanted = <String>{};
    for (final String name in TagName.dedupe(names)) {
      wanted.add(await _tagIdFor(name, now));
    }
    final List<NoteTagRow> existing = await (_db.select(
      _db.noteTags,
    )..where(($NoteTagsTable nt) => nt.noteId.equals(noteId))).get();
    final Set<String> live = <String>{
      for (final NoteTagRow link in existing)
        if (link.deletedAt == null) link.tagId,
    };
    for (final String tagId in wanted.difference(live)) {
      await _link(noteId, tagId, now);
    }
    for (final String tagId in live.difference(wanted)) {
      await (_db.update(_db.noteTags)..where(
            ($NoteTagsTable nt) =>
                nt.noteId.equals(noteId) & nt.tagId.equals(tagId),
          ))
          .write(
            NoteTagsCompanion(
              deletedAt: Value<DateTime?>(now),
              updatedAt: Value<DateTime>(now),
            ),
          );
    }
  }

  Future<void> _link(String noteId, String tagId, DateTime now) async {
    await _db
        .into(_db.noteTags)
        .insertOnConflictUpdate(
          NoteTagsCompanion.insert(
            noteId: noteId,
            tagId: tagId,
            createdAt: now,
            updatedAt: now,
            deletedAt: const Value<DateTime?>(null),
          ),
        );
  }

  Future<String> _tagIdFor(String name, DateTime now) async {
    final String clean = TagName.normalize(name);
    final String key = TagName.key(clean);
    final List<TagRow> matches =
        await (_db.select(_db.tags)
              ..where(($TagsTable t) => t.normalizedName.equals(key))
              ..orderBy(<OrderClauseGenerator<$TagsTable>>[
                // Live tags first.
                ($TagsTable t) => OrderingTerm.desc(t.deletedAt.isNull()),
                ($TagsTable t) => OrderingTerm.desc(t.updatedAt),
              ]))
            .get();
    for (final TagRow row in matches) {
      if (row.deletedAt == null) {
        return row.id;
      }
    }
    if (matches.isNotEmpty) {
      // Revive the most recently deleted tag with this name.
      final TagRow revived = matches.last;
      await (_db.update(
        _db.tags,
      )..where(($TagsTable t) => t.id.equals(revived.id))).write(
        TagsCompanion(
          name: Value<String>(clean),
          deletedAt: const Value<DateTime?>(null),
          updatedAt: Value<DateTime>(now),
          revision: Value<int>(revived.revision + 1),
        ),
      );
      return revived.id;
    }
    final String id = _ids.next('tag');
    await _db
        .into(_db.tags)
        .insert(
          TagsCompanion.insert(
            id: id,
            name: clean,
            normalizedName: key,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<List<Note>> _withTags(List<QueryRow> rows) async {
    if (rows.isEmpty) {
      return const <Note>[];
    }
    final List<String> ids = <String>[
      for (final QueryRow row in rows) row.read<String>('id'),
    ];
    final String placeholders = List<String>.filled(ids.length, '?').join(', ');
    final List<QueryRow> tagRows = await _db
        .customSelect(
          '''
SELECT nt.note_id, t.id, t.name, t.revision
  FROM note_tags nt
  JOIN tags t ON t.id = nt.tag_id
 WHERE nt.note_id IN ($placeholders)
   AND nt.deleted_at IS NULL
   AND t.deleted_at IS NULL
 ORDER BY t.name COLLATE NOCASE ASC''',
          variables: <Variable<Object>>[
            for (final String id in ids) Variable<String>(id),
          ],
        )
        .get();
    final Map<String, List<Tag>> byNote = <String, List<Tag>>{};
    for (final QueryRow row in tagRows) {
      byNote
          .putIfAbsent(row.read<String>('note_id'), () => <Tag>[])
          .add(
            Tag(
              id: row.read<String>('id'),
              name: row.read<String>('name'),
              revision: row.read<int>('revision'),
            ),
          );
    }
    return <Note>[
      for (final QueryRow row in rows)
        Note(
          id: row.read<String>('id'),
          title: row.read<String>('title'),
          body: row.read<String>('body'),
          pinned: row.read<bool>('pinned'),
          createdAt: row.read<DateTime>('created_at'),
          updatedAt: row.read<DateTime>('updated_at'),
          revision: row.read<int>('revision'),
          deletedAt: row.readNullable<DateTime>('deleted_at'),
          tags: List<Tag>.unmodifiable(
            byNote[row.read<String>('id')] ?? const <Tag>[],
          ),
        ),
    ];
  }
}
