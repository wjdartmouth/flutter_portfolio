import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/habits/data/habit_repository.dart';
import '../features/settings/data/theme_preferences.dart';

/// Bound in [main] to the real SharedPreferences implementations.
final habitRepositoryProvider = Provider<HabitRepository>((Ref ref) {
  throw UnimplementedError('habitRepositoryProvider must be overridden');
});

final themePreferencesProvider = Provider<ThemePreferences>((Ref ref) {
  throw UnimplementedError('themePreferencesProvider must be overridden');
});

/// Injectable clock so tests can freeze "today".
final clockProvider = Provider<DateTime Function()>((Ref ref) => DateTime.now);
