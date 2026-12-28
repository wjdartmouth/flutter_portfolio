import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/search_hit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftJournalRepository(
      db,
      clock: () => DateTime.utc(2026, 12, 28, 10),
    );
  });

  tearDown(() => db.close());

  Future<List<String>> search(String query) async {
    final List<SearchHit> hits = await repo.watchSearch(query).first;
    return hits.map((SearchHit h) => h.note.title).toList();
  }

  test('rebuildSearchIndex restores FTS5 after the index is cleared', () async {
    await repo.createNote(
      const NoteDraft(
        title: 'Kanji radicals',
        body: 'Radicals hint at meaning.',
        tagNames: <String>['Japanese'],
      ),
    );
    await repo.createNote(
      const NoteDraft(title: 'Drift streams', body: 'watch() re-runs.'),
    );
    final String gone = await repo.createNote(
      const NoteDraft(title: 'Deleted thought', body: 'gone'),
    );
    await repo.deleteNote(gone);

    expect(await search('radicals'), <String>['Kanji radicals']);
    expect(await search('japanese'), <String>['Kanji radicals']);

    await db.customStatement('DELETE FROM notes_fts');
    // Direct SQL does not notify Drift, so mark the tables the search
    // stream reads before checking that search is empty.
    db.markTablesUpdated(<TableInfo<Table, Object?>>{
      db.notes,
      db.tags,
      db.noteTags,
    });
    expect(await search('radicals'), isEmpty);
    expect(await search('japanese'), isEmpty);
    expect(await search('watch'), isEmpty);

    final int indexed = await repo.rebuildSearchIndex();
    expect(indexed, 2);
    expect(await search('radicals'), <String>['Kanji radicals']);
    expect(await search('japanese'), <String>['Kanji radicals']);
    expect(await search('watch'), <String>['Drift streams']);
    expect(await search('gone'), isEmpty);
  });
}
