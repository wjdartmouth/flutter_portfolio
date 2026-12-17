import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/journal_repository.dart';
import '../domain/note.dart';
import '../domain/note_draft.dart';
import '../domain/note_sort.dart';
import '../domain/search_hit.dart';

/// Sort chosen on the note list. Kept while other tabs are open.
final noteSortProvider = NotifierProvider<NoteSortController, NoteSort>(
  NoteSortController.new,
);

class NoteSortController extends Notifier<NoteSort> {
  @override
  NoteSort build() => NoteSort.updated;

  void setSort(NoteSort sort) => state = sort;
}

/// Live note list from the Drift stream, following [noteSortProvider].
final notesProvider = StreamProvider<List<Note>>((Ref ref) {
  final NoteSort sort = ref.watch(noteSortProvider);
  return ref.watch(journalRepositoryProvider).watchNotes(sort: sort);
});

/// Live notes carrying one tag.
final tagNotesProvider = StreamProvider.family<List<Note>, String>((
  Ref ref,
  String tagId,
) {
  final NoteSort sort = ref.watch(noteSortProvider);
  return ref
      .watch(journalRepositoryProvider)
      .watchNotes(sort: sort, tagId: tagId);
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

final journalStatsProvider = StreamProvider<JournalStats>((Ref ref) {
  return ref.watch(journalRepositoryProvider).watchStats();
});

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

  Future<void> renameTag(String id, String name) =>
      _repository.renameTag(id, name);

  Future<void> deleteTag(String id) => _repository.deleteTag(id);
}
