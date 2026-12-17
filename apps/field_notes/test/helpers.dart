import 'package:drift/native.dart';
import 'package:field_notes/app/app.dart';
import 'package:field_notes/app/providers.dart';
import 'package:field_notes/app/router.dart';
import 'package:field_notes/features/journal/data/app_database.dart';
import 'package:field_notes/features/journal/data/drift_journal_repository.dart';
import 'package:field_notes/features/journal/data/journal_repository.dart';
import 'package:field_notes/features/settings/data/theme_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final DateTime testNow = DateTime(2026, 12, 17, 9, 30);

/// In-memory database plus repository, closed when the test ends.
class TestJournal {
  TestJournal._(this.database, this.repository, this.themePreferences);

  final AppDatabase database;
  final JournalRepository repository;
  final InMemoryThemePreferences themePreferences;

  static Future<TestJournal> create({
    bool seeded = false,
    ThemeMode themeMode = ThemeMode.light,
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
    );
  }

  List<Override> get overrides => <Override>[
    journalRepositoryProvider.overrideWithValue(repository),
    themePreferencesProvider.overrideWithValue(themePreferences),
    clockProvider.overrideWithValue(() => testNow),
  ];
}

Future<TestJournal> pumpFieldNotes(
  WidgetTester tester, {
  bool seeded = false,
  String initialLocation = '/',
  JournalRepository? repository,
  bool settle = true,
}) async {
  final TestJournal journal = await TestJournal.create(seeded: seeded);
  final GoRouter router = createRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...journal.overrides,
        if (repository != null)
          journalRepositoryProvider.overrideWithValue(repository),
      ],
      child: FieldNotesApp(router: router),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return journal;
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
