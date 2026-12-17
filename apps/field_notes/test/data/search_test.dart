import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/search_hit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 17, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<List<String>> search(String query, {String? tagId}) async {
    final List<SearchHit> hits = await repo
        .watchSearch(query, tagId: tagId)
        .first;
    return hits.map((SearchHit h) => h.note.title).toList();
  }

  String marked(List<TextSegment> segments) {
    return segments
        .map((TextSegment s) => s.highlighted ? '[${s.text}]' : s.text)
        .join();
  }

  test('finds notes by title, body, and tag name', () async {
    await repo.createNote(const NoteDraft(title: 'Kanji practice'));
    await repo.createNote(
      const NoteDraft(title: 'Morning routine', body: 'Review kanji cards.'),
    );
    await repo.createNote(
      const NoteDraft(title: 'Notebook', tagNames: <String>['Kanji']),
    );
    await repo.createNote(const NoteDraft(title: 'Unrelated'));

    expect((await search('kanji')).toSet(), <String>{
      'Kanji practice',
      'Morning routine',
      'Notebook',
    });
  });

  test('ranks a title match above a body match', () async {
    await repo.createNote(
      const NoteDraft(title: 'Other', body: 'A passing mention of rivers.'),
    );
    await repo.createNote(const NoteDraft(title: 'Rivers'));
    expect(await search('rivers'), <String>['Rivers', 'Other']);
  });

  test('the last word matches as a prefix and all words must match', () async {
    await repo.createNote(const NoteDraft(title: 'Spaced repetition'));
    await repo.createNote(const NoteDraft(title: 'Spacing out'));
    expect((await search('spac')).toSet(), <String>{
      'Spaced repetition',
      'Spacing out',
    });
    expect(await search('spaced rep'), <String>['Spaced repetition']);
    expect(await search('repetition spaced'), <String>['Spaced repetition']);
    // Only the last word is a prefix.
    expect(await search('rep spaced'), isEmpty);
  });

  test('search ignores case and accents', () async {
    await repo.createNote(const NoteDraft(title: 'Café notes'));
    expect(await search('CAFE'), <String>['Café notes']);
  });

  test('FTS operators and punctuation are searched as plain text', () async {
    await repo.createNote(const NoteDraft(title: 'AND gate logic'));
    await repo.createNote(const NoteDraft(title: 'Nothing here'));
    expect(await search('AND'), <String>['AND gate logic']);
    expect(await search('"and('), <String>['AND gate logic']);
    expect(await search('***'), isEmpty);
    expect(await search('   '), isEmpty);
    expect(await search('NEAR(a b)'), isEmpty);
  });

  test('highlights matched words in the title and body excerpt', () async {
    await repo.createNote(
      const NoteDraft(
        title: 'Offline databases',
        body: 'The local database answers before the network does.',
      ),
    );
    final SearchHit hit = (await repo.watchSearch('datab').first).single;
    expect(marked(hit.title), 'Offline [databases]');
    expect(marked(hit.snippet), contains('[database]'));
  });

  test('deleted notes leave the index and return when restored', () async {
    final String id = await repo.createNote(
      const NoteDraft(title: 'Temporary thought'),
    );
    expect(await search('temporary'), <String>['Temporary thought']);
    await repo.deleteNote(id);
    expect(await search('temporary'), isEmpty);
    await repo.restoreNote(id);
    expect(await search('temporary'), <String>['Temporary thought']);
  });

  test(
    'the index follows edits, tag changes, renames, and tag deletes',
    () async {
      final String id = await repo.createNote(
        const NoteDraft(
          title: 'Draft',
          body: 'alpha',
          tagNames: <String>['Old'],
        ),
      );
      expect(await search('alpha'), <String>['Draft']);

      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Draft',
          body: 'beta',
          tagNames: <String>['Old'],
        ),
      );
      expect(await search('alpha'), isEmpty);
      expect(await search('beta'), <String>['Draft']);

      expect(await search('old'), <String>['Draft']);
      final List<TagWithCount> tags = await repo.watchTags().first;
      final String oldTag = tags.single.tag.id;
      await repo.renameTag(oldTag, 'Fresh');
      expect(await search('old'), isEmpty);
      expect(await search('fresh'), <String>['Draft']);

      await repo.updateNote(
        id,
        const NoteDraft(title: 'Draft', body: 'beta', tagNames: <String>[]),
      );
      expect(await search('fresh'), isEmpty);

      await repo.updateNote(
        id,
        const NoteDraft(
          title: 'Draft',
          body: 'beta',
          tagNames: <String>['Fresh'],
        ),
      );
      expect(await search('fresh'), <String>['Draft']);
      final String freshTag = (await repo.watchTags().first).single.tag.id;
      await repo.deleteTag(freshTag);
      expect(await search('fresh'), isEmpty);
      expect(await search('beta'), <String>['Draft']);
    },
  );

  test('search can be limited to one tag', () async {
    await repo.createNote(
      const NoteDraft(title: 'River one', tagNames: <String>['Geo']),
    );
    await repo.createNote(const NoteDraft(title: 'River two'));
    final String geo = (await repo.watchTags().first).single.tag.id;
    expect((await search('river')).toSet(), <String>{'River one', 'River two'});
    expect(await search('river', tagId: geo), <String>['River one']);
  });

  test('search results update when notes change', () async {
    final Future<List<int>> counts = repo
        .watchSearch('live')
        .map((List<SearchHit> hits) => hits.length)
        .take(2)
        .toList();
    await Future<void>.delayed(Duration.zero);
    await repo.createNote(const NoteDraft(title: 'Live query'));
    expect(await counts, <int>[0, 1]);
  });
}
