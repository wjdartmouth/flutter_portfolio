import 'package:drift/native.dart';
import 'package:field_notes/app/app.dart';
import 'package:field_notes/app/providers.dart';
import 'package:field_notes/app/router.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/data/journal_repository.dart';
import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:field_notes/features/settings/data/backup_store.dart';
import 'package:field_notes/features/settings/data/sort_preferences.dart';
import 'package:field_notes/features/settings/data/theme_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final DateTime testNow = DateTime(2026, 12, 17, 9, 30);

/// In-memory database plus repository, closed when the test ends.
class TestJournal {
  TestJournal._(
    this.database,
    this.repository,
    this.themePreferences,
    this.sortPreferences,
    this.backupStore,
  );

  final AppDatabase database;
  final JournalRepository repository;
  final InMemoryThemePreferences themePreferences;
  final InMemorySortPreferences sortPreferences;
  final InMemoryBackupStore backupStore;

  static Future<TestJournal> create({
    bool seeded = false,
    ThemeMode themeMode = ThemeMode.light,
    NoteSort noteSort = NoteSort.updated,
    InMemorySortPreferences? sortPreferences,
  }) async {
    final AppDatabase database = AppDatabase(NativeDatabase.memory());
    final DriftJournalRepository repository = DriftJournalRepository(
      database,
      clock: () => testNow,
    );
    if (seeded) {
      await repository.seedIfFirstLaunch();
    }
    return TestJournal._(
      database,
      repository,
      InMemoryThemePreferences(themeMode),
      sortPreferences ?? InMemorySortPreferences(noteSort),
      InMemoryBackupStore(clock: () => testNow),
    );
  }

  List<Override> get overrides => <Override>[
    journalRepositoryProvider.overrideWithValue(repository),
    themePreferencesProvider.overrideWithValue(themePreferences),
    sortPreferencesProvider.overrideWithValue(sortPreferences),
    clockProvider.overrideWithValue(() => testNow),
    backupStoreProvider.overrideWithValue(backupStore),
  ];
}

Future<TestJournal> pumpFieldNotes(
  WidgetTester tester, {
  bool seeded = false,
  String initialLocation = '/',
  JournalRepository? repository,
  bool settle = true,
  NoteSort noteSort = NoteSort.updated,
  InMemorySortPreferences? sortPreferences,
  TestJournal? journal,
  BackupStore? backupStore,
}) async {
  final TestJournal opened =
      journal ??
      await TestJournal.create(
        seeded: seeded,
        noteSort: noteSort,
        sortPreferences: sortPreferences,
      );
  final GoRouter router = createRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...opened.overrides,
        if (repository != null)
          journalRepositoryProvider.overrideWithValue(repository),
        if (backupStore != null)
          backupStoreProvider.overrideWithValue(backupStore),
      ],
      child: FieldNotesApp(router: router),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return opened;
}

/// Opens a bottom-navigation tab by its label.
Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// Unmounts the app at the end of a widget test and lets Drift's stream
/// queries finish closing, which they schedule on a zero-duration timer.
/// Call it as the last line of each widget test.
Future<void> closeFieldNotes(WidgetTester tester, TestJournal journal) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
  await tester.runAsync(journal.database.close);
}
