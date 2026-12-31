import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A backup file could not be read. [message] is a clear English sentence
/// that the Backup screen shows as-is.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One `notes` row in a backup, tombstones included.
@immutable
class BackupNote {
  const BackupNote({
    required this.id,
    required this.title,
    required this.body,
    required this.pinned,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.revision,
  });

  final String id;
  final String title;
  final String body;
  final bool pinned;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int revision;

  bool get isDeleted => deletedAt != null;
}

/// One `tags` row in a backup, tombstones included.
@immutable
class BackupTag {
  const BackupTag({
    required this.id,
    required this.name,
    required this.normalizedName,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.revision,
  });

  final String id;
  final String name;
  final String normalizedName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int revision;
}

/// One `note_tags` row in a backup, tombstones included.
@immutable
class BackupNoteTag {
  const BackupNoteTag({
    required this.noteId,
    required this.tagId,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
  });

  final String noteId;
  final String tagId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

/// One `note_versions` row in a backup: an earlier state of a note.
@immutable
class BackupNoteVersion {
  const BackupNoteVersion({
    required this.id,
    required this.noteId,
    required this.title,
    required this.body,
    required this.pinned,
    required this.tagNames,
    required this.noteRevision,
    required this.savedAt,
  });

  final String id;
  final String noteId;
  final String title;
  final String body;
  final bool pinned;
  final List<String> tagNames;
  final int noteRevision;
  final DateTime savedAt;
}

/// A versioned snapshot of the whole journal: every note, tag, and note–tag
/// link, including soft-deleted tombstones, with their stable ids,
/// timestamps, and revisions.
///
/// The JSON object has `format`, `format_version`, `schema_version`,
/// `created_at`, and the `notes`, `tags`, and `note_tags` lists. Backups
/// written at schema version 5 also carry an optional `note_versions` list;
/// older backups leave it out, and [noteVersions] is then null. Each row keeps
/// its database columns, including `deleted_at` (null while live) and
/// `revision`. Timestamps are UTC ISO 8601 strings.
@immutable
class JournalBackup {
  const JournalBackup({
    required this.schemaVersion,
    required this.createdAt,
    required this.notes,
    required this.tags,
    required this.noteTags,
    this.noteVersions,
    this.formatVersion = currentFormatVersion,
  });

  static const String formatName = 'fieldnotes-backup';
  static const int currentFormatVersion = 1;

  final int formatVersion;

  /// Database schema version that wrote the backup.
  final int schemaVersion;
  final DateTime createdAt;
  final List<BackupNote> notes;
  final List<BackupTag> tags;
  final List<BackupNoteTag> noteTags;

  /// Note version history, or null when the backup was written before
  /// version history existed and does not include it.
  final List<BackupNoteVersion>? noteVersions;

  /// Notes that are not in Recently Deleted.
  int get liveNoteCount =>
      notes.where((BackupNote note) => !note.isDeleted).length;

  int get deletedNoteCount => notes.length - liveNoteCount;

  String encode() {
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(<String, Object?>{
      'format': formatName,
      'format_version': formatVersion,
      'schema_version': schemaVersion,
      'created_at': _time(createdAt),
      'notes': <Object?>[
        for (final BackupNote n in notes)
          <String, Object?>{
            'id': n.id,
            'title': n.title,
            'body': n.body,
            'pinned': n.pinned,
            'created_at': _time(n.createdAt),
            'updated_at': _time(n.updatedAt),
            'deleted_at': n.deletedAt == null ? null : _time(n.deletedAt!),
            'revision': n.revision,
          },
      ],
      'tags': <Object?>[
        for (final BackupTag t in tags)
          <String, Object?>{
            'id': t.id,
            'name': t.name,
            'normalized_name': t.normalizedName,
            'created_at': _time(t.createdAt),
            'updated_at': _time(t.updatedAt),
            'deleted_at': t.deletedAt == null ? null : _time(t.deletedAt!),
            'revision': t.revision,
          },
      ],
      'note_tags': <Object?>[
        for (final BackupNoteTag l in noteTags)
          <String, Object?>{
            'note_id': l.noteId,
            'tag_id': l.tagId,
            'created_at': _time(l.createdAt),
            'updated_at': _time(l.updatedAt),
            'deleted_at': l.deletedAt == null ? null : _time(l.deletedAt!),
          },
      ],
      if (noteVersions != null)
        'note_versions': <Object?>[
          for (final BackupNoteVersion v in noteVersions!)
            <String, Object?>{
              'id': v.id,
              'note_id': v.noteId,
              'title': v.title,
              'body': v.body,
              'pinned': v.pinned,
              'tag_names': v.tagNames,
              'note_revision': v.noteRevision,
              'saved_at': _time(v.savedAt),
            },
        ],
    });
  }

  /// Parses and fully validates [source]. Throws [BackupFormatException]
  /// with a readable message for malformed JSON, another file format, an
  /// unsupported format version, missing fields, wrong field types, duplicate
  /// ids, and links that point at a missing note or tag.
  static JournalBackup decode(String source) {
    final Object? root;
    try {
      root = jsonDecode(source);
    } on FormatException {
      throw const BackupFormatException(
        'This backup is not valid JSON. Nothing was changed.',
      );
    }
    if (root is! Map<String, Object?>) {
      throw const BackupFormatException(
        'This file is not a FieldNotes backup. Nothing was changed.',
      );
    }
    final Object? format = root['format'];
    if (format != formatName) {
      throw const BackupFormatException(
        'This file is not a FieldNotes backup. Nothing was changed.',
      );
    }
    final Object? version = root['format_version'];
    if (version is! int) {
      throw const BackupFormatException(
        'This backup has no valid format version. Nothing was changed.',
      );
    }
    if (version < 1 || version > currentFormatVersion) {
      throw BackupFormatException(
        'This backup uses format version $version, which this version of '
        'FieldNotes cannot read. Nothing was changed.',
      );
    }

    final _Reader reader = _Reader(root, 'backup');
    final int schemaVersion = reader.integer('schema_version', min: 1);
    final DateTime createdAt = reader.time('created_at');

    final List<BackupNote> notes = <BackupNote>[];
    final Set<String> noteIds = <String>{};
    for (final _Reader row in reader.rows('notes')) {
      final String id = row.text('id', nonEmpty: true);
      if (!noteIds.add(id)) {
        throw BackupFormatException(
          'This backup lists the note "$id" twice. Nothing was changed.',
        );
      }
      notes.add(
        BackupNote(
          id: id,
          title: row.text('title'),
          body: row.text('body'),
          pinned: row.boolean('pinned'),
          createdAt: row.time('created_at'),
          updatedAt: row.time('updated_at'),
          deletedAt: row.optionalTime('deleted_at'),
          revision: row.integer('revision', min: 1),
        ),
      );
    }

    final List<BackupTag> tags = <BackupTag>[];
    final Set<String> tagIds = <String>{};
    for (final _Reader row in reader.rows('tags')) {
      final String id = row.text('id', nonEmpty: true);
      if (!tagIds.add(id)) {
        throw BackupFormatException(
          'This backup lists the tag "$id" twice. Nothing was changed.',
        );
      }
      tags.add(
        BackupTag(
          id: id,
          name: row.text('name'),
          normalizedName: row.text('normalized_name'),
          createdAt: row.time('created_at'),
          updatedAt: row.time('updated_at'),
          deletedAt: row.optionalTime('deleted_at'),
          revision: row.integer('revision', min: 1),
        ),
      );
    }

    final List<BackupNoteTag> links = <BackupNoteTag>[];
    final Set<String> linkKeys = <String>{};
    for (final _Reader row in reader.rows('note_tags')) {
      final String noteId = row.text('note_id', nonEmpty: true);
      final String tagId = row.text('tag_id', nonEmpty: true);
      if (!noteIds.contains(noteId) || !tagIds.contains(tagId)) {
        throw const BackupFormatException(
          'This backup links a tag to a note that is not in the backup. '
          'Nothing was changed.',
        );
      }
      if (!linkKeys.add('$noteId\u0000$tagId')) {
        throw const BackupFormatException(
          'This backup lists the same note and tag link twice. '
          'Nothing was changed.',
        );
      }
      links.add(
        BackupNoteTag(
          noteId: noteId,
          tagId: tagId,
          createdAt: row.time('created_at'),
          updatedAt: row.time('updated_at'),
          deletedAt: row.optionalTime('deleted_at'),
        ),
      );
    }

    // Optional: backups written before schema version 5 have no versions.
    List<BackupNoteVersion>? versions;
    if (root.containsKey('note_versions')) {
      versions = <BackupNoteVersion>[];
      final Set<String> versionIds = <String>{};
      for (final _Reader row in reader.rows('note_versions')) {
        final String id = row.text('id', nonEmpty: true);
        if (!versionIds.add(id)) {
          throw BackupFormatException(
            'This backup lists the note version "$id" twice. '
            'Nothing was changed.',
          );
        }
        final String noteId = row.text('note_id', nonEmpty: true);
        if (!noteIds.contains(noteId)) {
          throw const BackupFormatException(
            'This backup keeps a version of a note that is not in the '
            'backup. Nothing was changed.',
          );
        }
        versions.add(
          BackupNoteVersion(
            id: id,
            noteId: noteId,
            title: row.text('title'),
            body: row.text('body'),
            pinned: row.boolean('pinned'),
            tagNames: row.texts('tag_names'),
            noteRevision: row.integer('note_revision', min: 1),
            savedAt: row.time('saved_at'),
          ),
        );
      }
    }

    return JournalBackup(
      formatVersion: version,
      schemaVersion: schemaVersion,
      createdAt: createdAt,
      notes: List<BackupNote>.unmodifiable(notes),
      tags: List<BackupTag>.unmodifiable(tags),
      noteTags: List<BackupNoteTag>.unmodifiable(links),
      noteVersions: versions == null
          ? null
          : List<BackupNoteVersion>.unmodifiable(versions),
    );
  }

  static String _time(DateTime value) => value.toUtc().toIso8601String();
}

/// Reads typed fields from one JSON object and reports the path of a bad one.
class _Reader {
  _Reader(this._map, this._path);

  final Map<String, Object?> _map;
  final String _path;

  Never _bad(String field, String expected) {
    throw BackupFormatException(
      'This backup is damaged: "$_path.$field" is missing or is not '
      '$expected. Nothing was changed.',
    );
  }

  String text(String field, {bool nonEmpty = false}) {
    final Object? value = _map[field];
    if (value is! String || (nonEmpty && value.isEmpty)) {
      _bad(field, 'text');
    }
    return value;
  }

  int integer(String field, {int? min}) {
    final Object? value = _map[field];
    if (value is! int || (min != null && value < min)) {
      _bad(field, 'a whole number');
    }
    return value;
  }

  bool boolean(String field) {
    final Object? value = _map[field];
    if (value is! bool) {
      _bad(field, 'true or false');
    }
    return value;
  }

  DateTime time(String field) {
    final DateTime? value = _parseTime(_map[field]);
    if (value == null) {
      _bad(field, 'a date and time');
    }
    return value;
  }

  DateTime? optionalTime(String field) {
    if (!_map.containsKey(field)) {
      _bad(field, 'a date and time or null');
    }
    final Object? value = _map[field];
    if (value == null) {
      return null;
    }
    final DateTime? parsed = _parseTime(value);
    if (parsed == null) {
      _bad(field, 'a date and time or null');
    }
    return parsed;
  }

  List<String> texts(String field) {
    final Object? value = _map[field];
    if (value is! List<Object?>) {
      _bad(field, 'a list of text');
    }
    final List<String> result = <String>[];
    for (final Object? item in value) {
      if (item is! String) {
        _bad(field, 'a list of text');
      }
      result.add(item);
    }
    return result;
  }

  List<_Reader> rows(String field) {
    final Object? value = _map[field];
    if (value is! List<Object?>) {
      _bad(field, 'a list');
    }
    final List<_Reader> result = <_Reader>[];
    for (var i = 0; i < value.length; i++) {
      final Object? row = value[i];
      if (row is! Map<String, Object?>) {
        throw BackupFormatException(
          'This backup is damaged: "$_path.$field[$i]" is not an object. '
          'Nothing was changed.',
        );
      }
      result.add(_Reader(row, '$field[$i]'));
    }
    return result;
  }

  static DateTime? _parseTime(Object? value) {
    if (value is! String) {
      return null;
    }
    return DateTime.tryParse(value);
  }
}
