/// How the note list orders notes. Pinned notes always come first.
enum NoteSort {
  updated('Recently edited'),
  created('Recently created'),
  title('Title');

  const NoteSort(this.label);

  final String label;
}

/// Counts shown in Settings.
class JournalStats {
  const JournalStats({
    required this.noteCount,
    required this.tagCount,
    required this.deletedNoteCount,
  });

  final int noteCount;
  final int tagCount;

  /// Soft-deleted notes still stored as tombstones.
  final int deletedNoteCount;
}
