import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'features/journal/data/app_database.dart';
import 'features/journal/data/drift_journal_repository.dart';
import 'features/settings/data/backup_store.dart';
import 'features/settings/data/sort_preferences.dart';
import 'features/settings/data/theme_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final AppDatabase database = AppDatabase.open();
  final DriftJournalRepository repository = DriftJournalRepository(database);
  await repository.seedIfFirstLaunch();

  runApp(
    ProviderScope(
      overrides: <Override>[
        journalRepositoryProvider.overrideWithValue(repository),
        themePreferencesProvider.overrideWithValue(
          SharedPreferencesThemePreferences(prefs),
        ),
        sortPreferencesProvider.overrideWithValue(
          SharedPreferencesSortPreferences(prefs),
        ),
        databaseSizeProvider.overrideWithValue(_databaseSize),
        backupStoreProvider.overrideWithValue(DocumentsBackupStore()),
      ],
      child: const FieldNotesApp(),
    ),
  );
}

/// Bytes used by `field_notes.sqlite`, including its write-ahead log.
Future<int?> _databaseSize() async {
  if (kIsWeb) {
    return null;
  }
  try {
    final Directory dir = await getApplicationDocumentsDirectory();
    var total = 0;
    var found = false;
    for (final String suffix in <String>['', '-wal', '-shm']) {
      final File file = File('${dir.path}/field_notes.sqlite$suffix');
      if (file.existsSync()) {
        total += await file.length();
        found = true;
      }
    }
    return found ? total : null;
  } catch (_) {
    return null;
  }
}
