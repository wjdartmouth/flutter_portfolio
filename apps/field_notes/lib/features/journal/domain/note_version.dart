import 'package:flutter/foundation.dart';

import 'editor_draft.dart';

/// An earlier state of a note, saved just before an edit or a restore
/// replaced it.
///
/// [tagNames] are the note's tag names as they were at snapshot time, so a
/// version still shows its tags after a tag is renamed or deleted.
/// [noteRevision] is the revision the note had while it held this content.
@immutable
class NoteVersion {
  const NoteVersion({
    required this.id,
    required this.noteId,
    required this.title,
    required this.body,
    required this.pinned,
    required this.tagNames,
    required this.noteRevision,
    required this.savedAt,
  });

  /// Newest versions kept per note. Older ones are dropped.
  static const int maxPerNote = 20;

  final String id;
  final String noteId;
  final String title;
  final String body;
  final bool pinned;
  final List<String> tagNames;
  final int noteRevision;

  /// When this snapshot was taken.
  final DateTime savedAt;

  /// First non-empty line of the body, for list previews.
  String get preview {
    for (final String line in body.split('\n')) {
      final String trimmed = line.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return '';
  }

  static String encodeTags(List<String> tags) => EditorDraft.encodeTags(tags);

  static List<String> decodeTags(String json) => EditorDraft.decodeTags(json);

  @override
  bool operator ==(Object other) =>
      other is NoteVersion &&
      other.id == id &&
      other.noteId == noteId &&
      other.title == title &&
      other.body == body &&
      other.pinned == pinned &&
      listEquals(other.tagNames, tagNames) &&
      other.noteRevision == noteRevision &&
      other.savedAt == savedAt;

  @override
  int get hashCode => Object.hash(
    id,
    noteId,
    title,
    body,
    pinned,
    Object.hashAll(tagNames),
    noteRevision,
    savedAt,
  );
}
