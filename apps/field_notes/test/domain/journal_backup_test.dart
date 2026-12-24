import 'dart:convert';

import 'package:field_notes/features/journal/domain/journal_backup.dart';
import 'package:flutter_test/flutter_test.dart';

JournalBackup _sample() {
  return JournalBackup(
    schemaVersion: 3,
    createdAt: DateTime.utc(2026, 12, 24, 1, 30),
    notes: <BackupNote>[
      BackupNote(
        id: 'note_a',
        title: '敬語 notes',
        body: 'Line one\nLine two "quoted"',
        pinned: true,
        createdAt: DateTime.utc(2026, 12, 17, 9, 30),
        updatedAt: DateTime.utc(2026, 12, 18, 9, 30),
        deletedAt: null,
        revision: 4,
      ),
      BackupNote(
        id: 'note_b',
        title: 'Deleted',
        body: '',
        pinned: false,
        createdAt: DateTime.utc(2026, 12, 17, 9, 30),
        updatedAt: DateTime.utc(2026, 12, 19, 9, 30),
        deletedAt: DateTime.utc(2026, 12, 19, 9, 30),
        revision: 2,
      ),
    ],
    tags: <BackupTag>[
      BackupTag(
        id: 'tag_a',
        name: 'Japanese',
        normalizedName: 'japanese',
        createdAt: DateTime.utc(2026, 12, 17, 9, 30),
        updatedAt: DateTime.utc(2026, 12, 17, 9, 30),
        deletedAt: null,
        revision: 1,
      ),
    ],
    noteTags: <BackupNoteTag>[
      BackupNoteTag(
        noteId: 'note_a',
        tagId: 'tag_a',
        createdAt: DateTime.utc(2026, 12, 17, 9, 30),
        updatedAt: DateTime.utc(2026, 12, 17, 9, 30),
        deletedAt: null,
      ),
    ],
  );
}

Map<String, Object?> _json() =>
    jsonDecode(_sample().encode()) as Map<String, Object?>;

Matcher _failsWith(String fragment) => throwsA(
  isA<BackupFormatException>().having(
    (BackupFormatException e) => e.message,
    'message',
    allOf(contains(fragment), contains('Nothing was changed.')),
  ),
);

void main() {
  test('encodes the format header and every row', () {
    final Map<String, Object?> json = _json();
    expect(json['format'], 'fieldnotes-backup');
    expect(json['format_version'], 1);
    expect(json['schema_version'], 3);
    expect(json['created_at'], '2026-12-24T01:30:00.000Z');
    final List<Object?> notes = json['notes']! as List<Object?>;
    expect(notes, hasLength(2));
    final Map<String, Object?> first = notes.first! as Map<String, Object?>;
    expect(first.keys, containsAll(<String>['id', 'deleted_at', 'revision']));
    expect(first['pinned'], isTrue);
    expect(first['deleted_at'], isNull);
    final Map<String, Object?> second = notes.last! as Map<String, Object?>;
    expect(second['deleted_at'], '2026-12-19T09:30:00.000Z');
  });

  test('round trips notes, tombstones, tags, links, pins, and revisions', () {
    final JournalBackup decoded = JournalBackup.decode(_sample().encode());
    expect(decoded.schemaVersion, 3);
    expect(decoded.createdAt.toUtc(), DateTime.utc(2026, 12, 24, 1, 30));
    expect(decoded.liveNoteCount, 1);
    expect(decoded.deletedNoteCount, 1);

    final BackupNote a = decoded.notes.first;
    expect(a.id, 'note_a');
    expect(a.title, '敬語 notes');
    expect(a.body, 'Line one\nLine two "quoted"');
    expect(a.pinned, isTrue);
    expect(a.revision, 4);
    expect(a.createdAt.toUtc(), DateTime.utc(2026, 12, 17, 9, 30));
    expect(a.updatedAt.toUtc(), DateTime.utc(2026, 12, 18, 9, 30));
    expect(a.deletedAt, isNull);

    final BackupNote b = decoded.notes.last;
    expect(b.deletedAt!.toUtc(), DateTime.utc(2026, 12, 19, 9, 30));
    expect(b.revision, 2);

    expect(decoded.tags.single.normalizedName, 'japanese');
    expect(decoded.noteTags.single.noteId, 'note_a');
    expect(decoded.noteTags.single.tagId, 'tag_a');
  });

  test('rejects malformed JSON', () {
    expect(
      () => JournalBackup.decode('{"format": "fieldnotes-backup", '),
      _failsWith('not valid JSON'),
    );
  });

  test('rejects another file format', () {
    expect(
      () => JournalBackup.decode('[1, 2, 3]'),
      _failsWith('not a FieldNotes backup'),
    );
    final Map<String, Object?> json = _json()..['format'] = 'other-app';
    expect(
      () => JournalBackup.decode(jsonEncode(json)),
      _failsWith('not a FieldNotes backup'),
    );
  });

  test('rejects an unsupported format version', () {
    final Map<String, Object?> json = _json()..['format_version'] = 2;
    expect(
      () => JournalBackup.decode(jsonEncode(json)),
      _failsWith('format version 2'),
    );
    final Map<String, Object?> text = _json()..['format_version'] = '1';
    expect(
      () => JournalBackup.decode(jsonEncode(text)),
      _failsWith('no valid format version'),
    );
  });

  test('rejects missing fields and wrong field types', () {
    Map<String, Object?> withNote(
      String field,
      Object? value, {
      bool remove = false,
    }) {
      final Map<String, Object?> json = _json();
      final Map<String, Object?> note =
          (json['notes']! as List<Object?>).first! as Map<String, Object?>;
      if (remove) {
        note.remove(field);
      } else {
        note[field] = value;
      }
      return json;
    }

    expect(
      () => JournalBackup.decode(jsonEncode(withNote('pinned', 'yes'))),
      _failsWith('"notes[0].pinned"'),
    );
    expect(
      () => JournalBackup.decode(jsonEncode(withNote('revision', '4'))),
      _failsWith('"notes[0].revision"'),
    );
    expect(
      () => JournalBackup.decode(jsonEncode(withNote('revision', 0))),
      _failsWith('"notes[0].revision"'),
    );
    expect(
      () => JournalBackup.decode(jsonEncode(withNote('title', 12))),
      _failsWith('"notes[0].title"'),
    );
    expect(
      () =>
          JournalBackup.decode(jsonEncode(withNote('created_at', 'yesterday'))),
      _failsWith('"notes[0].created_at"'),
    );
    expect(
      () => JournalBackup.decode(
        jsonEncode(withNote('deleted_at', null, remove: true)),
      ),
      _failsWith('"notes[0].deleted_at"'),
    );
    expect(
      () => JournalBackup.decode(jsonEncode(withNote('id', ''))),
      _failsWith('"notes[0].id"'),
    );

    final Map<String, Object?> noNotes = _json()..remove('notes');
    expect(
      () => JournalBackup.decode(jsonEncode(noNotes)),
      _failsWith('"backup.notes"'),
    );
    final Map<String, Object?> badTags = _json()
      ..['tags'] = <String, Object?>{};
    expect(
      () => JournalBackup.decode(jsonEncode(badTags)),
      _failsWith('"backup.tags"'),
    );
    final Map<String, Object?> badRow = _json()..['note_tags'] = <Object?>[3];
    expect(
      () => JournalBackup.decode(jsonEncode(badRow)),
      _failsWith('"backup.note_tags[0]"'),
    );
  });

  test('rejects duplicate ids and dangling links', () {
    final Map<String, Object?> dup = _json();
    final List<Object?> notes = dup['notes']! as List<Object?>;
    notes.add(notes.first);
    expect(
      () => JournalBackup.decode(jsonEncode(dup)),
      _failsWith('lists the note "note_a" twice'),
    );

    final Map<String, Object?> dangling = _json();
    final Map<String, Object?> link =
        (dangling['note_tags']! as List<Object?>).first!
            as Map<String, Object?>;
    link['tag_id'] = 'tag_missing';
    expect(
      () => JournalBackup.decode(jsonEncode(dangling)),
      _failsWith('not in the backup'),
    );
  });
}
