import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'validation.dart';

/// Unsaved editor content stored locally while a note is being written.
///
/// Drafts are keyed by [keyFor]: the note id when editing, `new` for a blank
/// new note, and `new:<tagId>` for a new note started from a tag's list.
@immutable
class EditorDraft {
  const EditorDraft({
    required this.key,
    required this.title,
    required this.body,
    required this.tagNames,
    required this.pinned,
    required this.updatedAt,
    this.baseRevision,
  });

  static const String newNoteKey = 'new';

  /// Draft key for the editor showing [noteId], or for a new note started
  /// with [initialTagId].
  static String keyFor({String? noteId, String? initialTagId}) {
    if (noteId != null) {
      return noteId;
    }
    return initialTagId == null ? newNoteKey : '$newNoteKey:$initialTagId';
  }

  final String key;
  final String title;
  final String body;

  /// Tags as they would be saved, including text still typed in the tag field.
  final List<String> tagNames;
  final bool pinned;
  final DateTime updatedAt;

  /// Revision of the saved note when the editor opened. Null for a new note.
  final int? baseRevision;

  /// Whether this draft holds the same writing as [title], [body], [tagNames],
  /// and [pinned]. Tag names compare the way the editor compares them: in
  /// order, ignoring case and surrounding "#" and spaces.
  bool matches({
    required String title,
    required String body,
    required List<String> tagNames,
    required bool pinned,
  }) {
    if (this.title != title || this.body != body || this.pinned != pinned) {
      return false;
    }
    if (this.tagNames.length != tagNames.length) {
      return false;
    }
    for (var i = 0; i < tagNames.length; i++) {
      if (TagName.key(this.tagNames[i]) != TagName.key(tagNames[i])) {
        return false;
      }
    }
    return true;
  }

  static String encodeTags(List<String> tags) => jsonEncode(tags);

  /// Tag names from the stored JSON. Unreadable values become no tags.
  static List<String> decodeTags(String json) {
    try {
      final Object? value = jsonDecode(json);
      if (value is List<Object?>) {
        return <String>[
          for (final Object? item in value)
            if (item is String) item,
        ];
      }
    } on FormatException {
      // Fall through.
    }
    return const <String>[];
  }

  @override
  bool operator ==(Object other) =>
      other is EditorDraft &&
      other.key == key &&
      other.title == title &&
      other.body == body &&
      listEquals(other.tagNames, tagNames) &&
      other.pinned == pinned &&
      other.updatedAt == updatedAt &&
      other.baseRevision == baseRevision;

  @override
  int get hashCode => Object.hash(
    key,
    title,
    body,
    Object.hashAll(tagNames),
    pinned,
    updatedAt,
    baseRevision,
  );
}
