import '../domain/editor_draft.dart';
import '../domain/journal_backup.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_sort.dart';
import '../domain/note_version.dart';
import '../domain/recent_search.dart';
import '../domain/search_hit.dart';

/// Persistence boundary for notes and tags. Widgets and notifiers talk to
/// this interface; only the Drift implementation touches SQLite.
///
/// Reads are streams, so a list updates whenever the underlying rows change.
abstract class JournalRepository {
  /// Live notes, pinned first, then by [sort]. Optionally only notes with
  /// [tagId].
  Stream<List<Note>> watchNotes({
    NoteSort sort = NoteSort.updated,
    String? tagId,
  });

  /// Soft-deleted notes, most recently deleted first.
  Stream<List<Note>> watchDeletedNotes();

  /// One live note, or null when it does not exist or was deleted.
  Stream<Note?> watchNote(String id);

  Future<Note?> findNote(String id);

  /// Creates a note and returns its id.
  Future<String> createNote(NoteDraft draft);

  Future<void> updateNote(String id, NoteDraft draft);

  Future<void> setPinned(String id, bool pinned);

  /// Soft-deletes the note. It leaves every list and the search index but
  /// stays in the database as a tombstone until [restoreNote] or a purge.
  Future<void> deleteNote(String id);

  Future<void> restoreNote(String id);

  /// Removes a soft-deleted note, its tag links, and its version history. Live notes are left
  /// untouched. The FTS5 delete trigger drops the note from the index.
  Future<void> permanentlyDeleteNote(String id);

  /// Permanently removes every soft-deleted note, its tag links, and its
  /// version history.
  Future<void> purgeDeletedNotes();

  /// Full-text search over title, body, and tag names, best match first.
  /// An empty query yields no results.
  Stream<List<SearchHit>> watchSearch(String query, {String? tagId});

  /// Recent searches, most recent first, at most [limit] rows.
  Stream<List<RecentSearch>> watchRecentSearches({int limit = 8});

  /// Records [query] as a recent search. Whitespace is trimmed; empty
  /// queries are ignored. A repeat of the same normalized query moves to
  /// the top. Oldest rows beyond [RecentSearch.maxStored] are dropped.
  Future<void> recordRecentSearch(String query);

  /// Removes the recent search stored under [normalizedQuery], if any.
  Future<void> deleteRecentSearch(String normalizedQuery);

  /// Removes every recent search.
  Future<void> clearRecentSearches();

  /// Rebuilds `notes_fts` from live notes and their live tags in one
  /// transaction. Returns the number of live notes indexed.
  Future<int> rebuildSearchIndex();

  /// SQLite schema version of the open database.
  int get schemaVersion;

  /// Live tags with their live note counts, sorted by name.
  Stream<List<TagWithCount>> watchTags();

  Stream<Tag?> watchTag(String id);

  /// Renames a tag. Renaming to the name of another live tag merges the two.
  Future<void> renameTag(String id, String name);

  /// Soft-deletes a tag and its links. Notes keep their text.
  Future<void> deleteTag(String id);

  Future<JournalStats> stats();

  /// Live and deleted row counts, for tests and diagnostics.
  Stream<JournalStats> watchStats();

  /// Inserts the sample notes on the very first launch only.
  Future<void> seedIfFirstLaunch();

  // ------------------------------------------------------------- backups

  /// Every note, tag, and note–tag link, tombstones included, as a snapshot
  /// stamped with [createdAt] (defaults to now). Note version history is
  /// included.
  Future<JournalBackup> exportBackup({DateTime? createdAt});

  /// Replaces the whole journal with [backup] in one transaction: notes,
  /// tags, and links are swapped, the FTS5 index is rebuilt, the
  /// samples-seeded flag is set, unsaved drafts and recent searches are
  /// cleared, and version history is replaced by the backup's versions.
  /// A backup without versions (written before schema version 5) clears
  /// version history. Callers validate the backup with
  /// [JournalBackup.decode] first. Existing backups stay readable; they do
  /// not include drafts, recent searches, or versions.
  Future<void> restoreBackup(JournalBackup backup);

  // -------------------------------------------------------------- drafts

  /// The unsaved draft stored under [key], or null.
  Future<EditorDraft?> loadDraft(String key);

  /// Stores [draft], replacing any earlier draft with the same key.
  Future<void> saveDraft(EditorDraft draft);

  /// Removes the draft stored under [key], if any.
  Future<void> clearDraft(String key);

  // ------------------------------------------------------ version history

  /// Earlier states of one note, newest first, at most
  /// [NoteVersion.maxPerNote].
  Stream<List<NoteVersion>> watchNoteVersions(String noteId);

  /// One stored version of [noteId], or null when it does not exist or
  /// belongs to another note.
  Future<NoteVersion?> findNoteVersion(String noteId, String versionId);

  /// Writes [versionId]'s title, body, pin, and tags back onto the live note
  /// [noteId], after saving the note's current content as a new version so
  /// the restore can itself be undone. Bumps the note revision. Tag names
  /// that no longer exist as live tags are reused, revived, or created the
  /// same way the editor creates tags. Throws [StateError] when the note is
  /// missing or deleted, or the version does not belong to it.
  Future<void> restoreNoteVersion(String noteId, String versionId);
}
