import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'features/habits/data/shared_preferences_habit_repository.dart';
import 'features/settings/data/theme_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: <Override>[
        habitRepositoryProvider.overrideWithValue(
          SharedPreferencesHabitRepository(prefs),
        ),
        themePreferencesProvider.overrideWithValue(
          SharedPreferencesThemePreferences(prefs),
        ),
      ],
      child: const FocusTrackApp(),
    ),
  );
}
