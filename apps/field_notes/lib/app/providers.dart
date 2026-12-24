import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/journal/data/journal_repository.dart';
import '../features/settings/data/backup_service.dart';
import '../features/settings/data/backup_store.dart';
import '../features/settings/data/sort_preferences.dart';
import '../features/settings/data/theme_preferences.dart';
import 'id_generator.dart';

/// Bound in [main] to the Drift repository. Tests override it with a
/// repository on an in-memory database.
final journalRepositoryProvider = Provider<JournalRepository>((Ref ref) {
  throw UnimplementedError('journalRepositoryProvider must be overridden');
});

final themePreferencesProvider = Provider<ThemePreferences>((Ref ref) {
  throw UnimplementedError('themePreferencesProvider must be overridden');
});

final sortPreferencesProvider = Provider<SortPreferences>((Ref ref) {
  throw UnimplementedError('sortPreferencesProvider must be overridden');
});

/// Injectable clock so tests can freeze "today".
final clockProvider = Provider<DateTime Function()>((Ref ref) => DateTime.now);

final idGeneratorProvider = Provider<IdGenerator>((Ref ref) => IdGenerator());

/// Size of the database file in bytes, or null when it cannot be read (for
/// example on the web). Bound in [main].
final databaseSizeProvider = Provider<Future<int?> Function()>(
  (Ref ref) =>
      () async => null,
);

/// Where backup files live. Bound in [main] to the documents directory;
/// tests override it with [InMemoryBackupStore].
final backupStoreProvider = Provider<BackupStore>((Ref ref) {
  throw UnimplementedError('backupStoreProvider must be overridden');
});

/// Creates, lists, restores, and deletes journal backups.
final backupServiceProvider = Provider<BackupService>((Ref ref) {
  return BackupService(
    repository: ref.watch(journalRepositoryProvider),
    store: ref.watch(backupStoreProvider),
    clock: ref.watch(clockProvider),
  );
});
