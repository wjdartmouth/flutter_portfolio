import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/library/data/library_repository.dart';
import '../features/settings/data/theme_preferences.dart';
import 'id_generator.dart';

/// Bound in [main] to the SharedPreferences implementation.
final libraryRepositoryProvider = Provider<LibraryRepository>((Ref ref) {
  throw UnimplementedError('libraryRepositoryProvider must be overridden');
});

final themePreferencesProvider = Provider<ThemePreferences>((Ref ref) {
  throw UnimplementedError('themePreferencesProvider must be overridden');
});

/// Injectable clock so tests can freeze "today".
final clockProvider = Provider<DateTime Function()>((Ref ref) => DateTime.now);

final idGeneratorProvider = Provider<IdGenerator>((Ref ref) => IdGenerator());
