import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_sort.dart';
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

  /// Removes a soft-deleted note and its tag links. Live notes are left
  /// untouched. The FTS5 delete trigger drops the note from the index.
  Future<void> permanentlyDeleteNote(String id);

  /// Permanently removes every soft-deleted note and its tag links.
  Future<void> purgeDeletedNotes();

  /// Full-text search over title, body, and tag names, best match first.
  /// An empty query yields no results.
  Stream<List<SearchHit>> watchSearch(String query, {String? tagId});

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
}
