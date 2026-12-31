import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../settings/data/sort_preferences.dart';
import '../data/journal_repository.dart';
import '../domain/editor_draft.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_sort.dart';
import '../domain/note_version.dart';
import '../domain/recent_search.dart';
import '../domain/search_hit.dart';

/// Sort chosen on the note list. Loaded from disk and kept while other tabs
/// are open. Falls back to [NoteSort.updated] until the saved value arrives.
final noteSortProvider = AsyncNotifierProvider<NoteSortController, NoteSort>(
  NoteSortController.new,
);

class NoteSortController extends AsyncNotifier<NoteSort> {
  SortPreferences get _prefs => ref.read(sortPreferencesProvider);

  @override
  Future<NoteSort> build() => _prefs.load();

  Future<void> setSort(NoteSort sort) async {
    state = AsyncData<NoteSort>(sort);
    await _prefs.save(sort);
  }
}

/// Saved sort, or null while that preference is still loading.
NoteSort? _readySort(Ref ref) {
  final AsyncValue<NoteSort> sort = ref.watch(noteSortProvider);
  return sort.maybeWhen(
    data: (NoteSort value) => value,
    error: (Object error, StackTrace stackTrace) => NoteSort.updated,
    orElse: () => null,
  );
}

/// Holds a [StreamProvider] in loading until the saved sort is known, so the
/// note list does not subscribe twice and flash the default order.
Stream<List<Note>> _notesWhenSortReady(
  Ref ref,
  Stream<List<Note>> Function(NoteSort sort) watch,
) {
  final NoteSort? sort = _readySort(ref);
  if (sort == null) {
    final StreamController<List<Note>> pending = StreamController<List<Note>>();
    ref.onDispose(pending.close);
    return pending.stream;
  }
  return watch(sort);
}

/// Live note list from the Drift stream, following [noteSortProvider].
final notesProvider = StreamProvider<List<Note>>((Ref ref) {
  return _notesWhenSortReady(
    ref,
    (NoteSort sort) =>
        ref.watch(journalRepositoryProvider).watchNotes(sort: sort),
  );
});

/// Soft-deleted notes for Recently Deleted.
final deletedNotesProvider = StreamProvider<List<Note>>((Ref ref) {
  return ref.watch(journalRepositoryProvider).watchDeletedNotes();
});

/// Live notes carrying one tag.
final tagNotesProvider = StreamProvider.family<List<Note>, String>((
  Ref ref,
  String tagId,
) {
  return _notesWhenSortReady(
    ref,
    (NoteSort sort) => ref
        .watch(journalRepositoryProvider)
        .watchNotes(sort: sort, tagId: tagId),
  );
});

/// One live note for the editor. Null once it is deleted.
final noteProvider = StreamProvider.family<Note?, String>((
  Ref ref,
  String noteId,
) {
  return ref.watch(journalRepositoryProvider).watchNote(noteId);
});

/// Live tags with note counts.
final tagsProvider = StreamProvider<List<TagWithCount>>((Ref ref) {
  return ref.watch(journalRepositoryProvider).watchTags();
});

final tagProvider = StreamProvider.family<Tag?, String>((
  Ref ref,
  String tagId,
) {
  return ref.watch(journalRepositoryProvider).watchTag(tagId);
});

/// Search text and optional tag filter on the Search screen. Kept in
/// Riverpod so it survives opening a result and coming back.
final searchQueryProvider =
    NotifierProvider<SearchQueryController, SearchState>(
      SearchQueryController.new,
    );

class SearchState {
  const SearchState({this.text = '', this.tagId});

  final String text;
  final String? tagId;

  SearchState copyWith({String? text, String? tagId, bool clearTag = false}) {
    return SearchState(
      text: text ?? this.text,
      tagId: clearTag ? null : tagId ?? this.tagId,
    );
  }
}

class SearchQueryController extends Notifier<SearchState> {
  @override
  SearchState build() => const SearchState();

  void setText(String text) => state = state.copyWith(text: text);

  /// Selects [tagId], or clears the filter when it is already selected.
  void toggleTag(String tagId) {
    state = state.tagId == tagId
        ? state.copyWith(clearTag: true)
        : state.copyWith(tagId: tagId);
  }

  void clearTag() => state = state.copyWith(clearTag: true);
}

/// Search results for the current query, straight from the FTS5 index.
final searchResultsProvider = StreamProvider<List<SearchHit>>((Ref ref) {
  final SearchState query = ref.watch(searchQueryProvider);
  return ref
      .watch(journalRepositoryProvider)
      .watchSearch(query.text, tagId: query.tagId);
});

/// Recent searches stored in SQLite, most recent first.
final recentSearchesProvider = StreamProvider<List<RecentSearch>>((Ref ref) {
  return ref.watch(journalRepositoryProvider).watchRecentSearches();
});

/// SQLite schema version shown under Settings → Storage.
final schemaVersionProvider = Provider<int>((Ref ref) {
  return ref.watch(journalRepositoryProvider).schemaVersion;
});

final journalStatsProvider = StreamProvider<JournalStats>((Ref ref) {
  return ref.watch(journalRepositoryProvider).watchStats();
});

/// Earlier states of one note, newest first.
final noteVersionsProvider = StreamProvider.family<List<NoteVersion>, String>((
  Ref ref,
  String noteId,
) {
  return ref.watch(journalRepositoryProvider).watchNoteVersions(noteId);
});

/// Identifies one version of one note.
typedef NoteVersionRef = ({String noteId, String versionId});

/// One stored version, read once. Null when it is no longer kept.
final noteVersionProvider = FutureProvider.family<NoteVersion?, NoteVersionRef>(
  (Ref ref, NoteVersionRef key) {
    // Re-read when this note's history changes, for example after a restore.
    ref.watch(noteVersionsProvider(key.noteId));
    return ref
        .watch(journalRepositoryProvider)
        .findNoteVersion(key.noteId, key.versionId);
  },
);

/// Write actions. Reads stay on the stream providers above.
final journalActionsProvider = Provider<JournalActions>((Ref ref) {
  return JournalActions(ref.watch(journalRepositoryProvider));
});

class JournalActions {
  const JournalActions(this._repository);

  final JournalRepository _repository;

  Future<String> createNote(NoteDraft draft) => _repository.createNote(draft);

  Future<void> updateNote(String id, NoteDraft draft) =>
      _repository.updateNote(id, draft);

  Future<void> setPinned(String id, bool pinned) =>
      _repository.setPinned(id, pinned);

  Future<void> deleteNote(String id) => _repository.deleteNote(id);

  Future<void> restoreNote(String id) => _repository.restoreNote(id);

  Future<void> permanentlyDeleteNote(String id) =>
      _repository.permanentlyDeleteNote(id);

  Future<void> purgeDeletedNotes() => _repository.purgeDeletedNotes();

  Future<void> renameTag(String id, String name) =>
      _repository.renameTag(id, name);

  Future<void> deleteTag(String id) => _repository.deleteTag(id);

  Future<EditorDraft?> loadDraft(String key) => _repository.loadDraft(key);

  Future<void> saveDraft(EditorDraft draft) => _repository.saveDraft(draft);

  Future<void> clearDraft(String key) => _repository.clearDraft(key);

  Future<void> recordRecentSearch(String query) =>
      _repository.recordRecentSearch(query);

  Future<void> deleteRecentSearch(String normalizedQuery) =>
      _repository.deleteRecentSearch(normalizedQuery);

  Future<void> clearRecentSearches() => _repository.clearRecentSearches();

  Future<int> rebuildSearchIndex() => _repository.rebuildSearchIndex();

  Future<void> restoreNoteVersion(String noteId, String versionId) =>
      _repository.restoreNoteVersion(noteId, versionId);
}
