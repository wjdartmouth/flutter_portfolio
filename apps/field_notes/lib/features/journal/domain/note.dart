import 'package:flutter/foundation.dart';

/// A tag as the UI shows it.
@immutable
class Tag {
  const Tag({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Tag && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A tag with how many live notes carry it.
@immutable
class TagWithCount {
  const TagWithCount({required this.tag, required this.noteCount});

  final Tag tag;
  final int noteCount;

  @override
  bool operator ==(Object other) =>
      other is TagWithCount && other.tag == tag && other.noteCount == noteCount;

  @override
  int get hashCode => Object.hash(tag, noteCount);
}

/// One journal note with its live tags.
@immutable
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    this.pinned = false,
    this.tags = const <Tag>[],
  });

  final String id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Tag> tags;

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

  Note copyWith({
    String? title,
    String? body,
    bool? pinned,
    DateTime? updatedAt,
    List<Tag>? tags,
  }) {
    return Note(
      id: id,
      title: title ?? this.title,
      body: body ?? this.body,
      pinned: pinned ?? this.pinned,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      tags: tags ?? this.tags,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Note &&
        other.id == id &&
        other.title == title &&
        other.body == body &&
        other.pinned == pinned &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt &&
        listEquals(other.tags, tags);
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    body,
    pinned,
    createdAt,
    updatedAt,
    Object.hashAll(tags),
  );
}
