import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 17, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<Map<String, int>> tagCounts() async {
    final List<TagWithCount> tags = await repo.watchTags().first;
    return <String, int>{
      for (final TagWithCount t in tags) t.tag.name: t.noteCount,
    };
  }

  Future<String> tagId(String name) async {
    final List<TagWithCount> tags = await repo.watchTags().first;
    return tags.firstWhere((TagWithCount t) => t.tag.name == name).tag.id;
  }

  test(
    'tags are reused regardless of case and duplicates are dropped',
    () async {
      await repo.createNote(
        const NoteDraft(
          title: 'One',
          tagNames: <String>['Flutter', 'flutter '],
        ),
      );
      await repo.createNote(
        const NoteDraft(title: 'Two', tagNames: <String>['FLUTTER', 'Dart']),
      );
      expect(await tagCounts(), <String, int>{'Dart': 1, 'Flutter': 2});
    },
  );

  test('filtering by tag returns only live notes with that tag', () async {
    final String a = await repo.createNote(
      const NoteDraft(title: 'A', tagNames: <String>['Shared']),
    );
    now = now.add(const Duration(minutes: 1));
    await repo.createNote(
      const NoteDraft(title: 'B', tagNames: <String>['Shared', 'Other']),
    );
    await repo.createNote(const NoteDraft(title: 'C'));
    final String shared = await tagId('Shared');

    Future<List<String>> list() async =>
        (await repo.watchNotes(tagId: shared).first)
            .map((Note n) => n.title)
            .toList();

    expect(await list(), <String>['B', 'A']);
    await repo.deleteNote(a);
    expect(await list(), <String>['B']);
    expect(await tagCounts(), <String, int>{'Other': 1, 'Shared': 1});
  });

  test(
    'removing a tag from a note tombstones the link, re-adding revives it',
    () async {
      final String id = await repo.createNote(
        const NoteDraft(title: 'A', tagNames: <String>['Keep', 'Drop']),
      );
      await repo.updateNote(
        id,
        const NoteDraft(title: 'A', tagNames: <String>['Keep']),
      );
      expect((await repo.findNote(id))!.tags.map((Tag t) => t.name), <String>[
        'Keep',
      ]);
      final removed = await db
          .customSelect(
            'SELECT count(*) AS c FROM note_tags WHERE deleted_at IS NOT NULL',
          )
          .getSingle();
      expect(removed.read<int>('c'), 1);

      await repo.updateNote(
        id,
        const NoteDraft(title: 'A', tagNames: <String>['Keep', 'drop']),
      );
      expect((await repo.findNote(id))!.tags.map((Tag t) => t.name), <String>[
        'Drop',
        'Keep',
      ]);
      final links = await db
          .customSelect('SELECT count(*) AS c FROM note_tags')
          .getSingle();
      expect(links.read<int>('c'), 2);
    },
  );

  test('renaming a tag updates its notes', () async {
    await repo.createNote(
      const NoteDraft(title: 'A', tagNames: <String>['writng']),
    );
    await repo.renameTag(await tagId('writng'), 'Writing');
    expect(await tagCounts(), <String, int>{'Writing': 1});
    final List<Note> notes = await repo.watchNotes().first;
    expect(notes.single.tags.single.name, 'Writing');
    expect(notes.single.tags.single.revision, 2);
  });

  test('renaming onto an existing tag merges the notes', () async {
    await repo.createNote(
      const NoteDraft(title: 'A', tagNames: <String>['Study']),
    );
    await repo.createNote(
      const NoteDraft(title: 'B', tagNames: <String>['Learning']),
    );
    await repo.createNote(
      const NoteDraft(title: 'C', tagNames: <String>['Study', 'Learning']),
    );
    await repo.renameTag(await tagId('Learning'), 'study');
    expect(await tagCounts(), <String, int>{'Study': 3});
    final List<TagWithCount> tags = await repo.watchTags().first;
    expect(tags.single.tag.revision, 2);
    final retired = await db
        .customSelect(
          "SELECT revision FROM tags WHERE name = 'Learning'",
        )
        .getSingle();
    expect(retired.read<int>('revision'), 2);
  });

  test(
    'deleting a tag keeps the notes and a new tag with its name works',
    () async {
      final String id = await repo.createNote(
        const NoteDraft(title: 'A', tagNames: <String>['Temp', 'Stay']),
      );
      final String temp = await tagId('Temp');
      await repo.deleteTag(temp);
      final retired = await db
          .customSelect("SELECT revision FROM tags WHERE id = '$temp'")
          .getSingle();
      expect(retired.read<int>('revision'), 2);
      expect(await tagCounts(), <String, int>{'Stay': 1});
      expect(await repo.watchTag(temp).first, isNull);
      expect((await repo.findNote(id))!.tags.map((Tag t) => t.name), <String>[
        'Stay',
      ]);

      await repo.updateNote(
        id,
        const NoteDraft(title: 'A', tagNames: <String>['Stay', 'temp']),
      );
      expect(await tagCounts(), <String, int>{'Stay': 1, 'temp': 1});
      final rows = await db
          .customSelect('SELECT count(*) AS c FROM tags')
          .getSingle();
      // The deleted tag row was revived instead of duplicated.
      expect(rows.read<int>('c'), 2);
    },
  );

  test('renaming rejects invalid names', () async {
    await repo.createNote(const NoteDraft(title: 'A', tagNames: <String>['X']));
    final String x = await tagId('X');
    expect(() => repo.renameTag(x, '  '), throwsArgumentError);
    expect(() => repo.renameTag(x, 'a,b'), throwsArgumentError);
  });
}
