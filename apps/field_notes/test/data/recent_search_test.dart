import 'package:drift/native.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/domain/journal_backup.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/journal/domain/recent_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late DriftJournalRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime.utc(2026, 12, 28, 9, 30);
    repo = DriftJournalRepository(db, clock: () => now);
  });

  tearDown(() => db.close());

  Future<List<String>> queries({int limit = 8}) async {
    final List<RecentSearch> rows = await repo
        .watchRecentSearches(limit: limit)
        .first;
    return rows.map((RecentSearch r) => r.queryText).toList();
  }

  test('records trimmed queries and ignores empty ones', () async {
    await repo.recordRecentSearch('   ');
    await repo.recordRecentSearch('');
    expect(await queries(), isEmpty);

    await repo.recordRecentSearch('  Kanji   practice  ');
    expect(await queries(), <String>['Kanji practice']);
    final RecentSearch stored = (await repo.watchRecentSearches().first).single;
    expect(stored.normalizedQuery, 'kanji practice');
    expect(stored.searchedAt.toUtc(), now);
  });

  test(
    'repeat searches upsert by normalized key and move to the top',
    () async {
      await repo.recordRecentSearch('sqlite');
      now = now.add(const Duration(minutes: 1));
      await repo.recordRecentSearch('kanji');
      now = now.add(const Duration(minutes: 1));
      await repo.recordRecentSearch('  SQLITE  ');

      expect(await queries(), <String>['SQLITE', 'kanji']);
      final int count =
          (await db
                  .customSelect('SELECT count(*) AS c FROM recent_searches')
                  .getSingle())
              .read<int>('c');
      expect(count, 2);
    },
  );

  test('keeps only the most recent searches up to the cap', () async {
    for (var i = 1; i <= RecentSearch.maxStored + 2; i++) {
      now = now.add(const Duration(minutes: 1));
      await repo.recordRecentSearch('query $i');
    }
    final List<String> stored = await queries();
    expect(stored, hasLength(RecentSearch.maxStored));
    expect(stored.first, 'query ${RecentSearch.maxStored + 2}');
    expect(stored, isNot(contains('query 1')));
    expect(stored, isNot(contains('query 2')));
  });

  test('delete and clear remove stored searches', () async {
    await repo.recordRecentSearch('one');
    now = now.add(const Duration(minutes: 1));
    await repo.recordRecentSearch('two');
    await repo.deleteRecentSearch('one');
    expect(await queries(), <String>['two']);
    await repo.clearRecentSearches();
    expect(await queries(), isEmpty);
  });

  test('watchRecentSearches updates when a search is recorded', () async {
    final Future<List<int>> counts = repo
        .watchRecentSearches()
        .map((List<RecentSearch> rows) => rows.length)
        .take(2)
        .toList();
    await Future<void>.delayed(Duration.zero);
    await repo.recordRecentSearch('live');
    expect(await counts, <int>[0, 1]);
  });

  test(
    'restoreBackup clears recent searches and still reads old backups',
    () async {
      await repo.createNote(const NoteDraft(title: 'Kept'));
      final JournalBackup backup = await repo.exportBackup();
      expect(backup.schemaVersion, 5);

      await repo.recordRecentSearch('kanji');
      expect(await queries(), <String>['kanji']);

      // A backup written at schema 3 is still valid JSON for restore.
      final String encoded = backup.encode().replaceFirst(
        '"schema_version": 5',
        '"schema_version": 3',
      );
      await repo.restoreBackup(JournalBackup.decode(encoded));
      expect(await queries(), isEmpty);
      expect((await repo.watchNotes().first).single.title, 'Kept');
    },
  );
}
