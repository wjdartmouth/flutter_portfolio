import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/providers.dart';
import 'features/library/data/shared_preferences_library_repository.dart';
import 'features/settings/data/theme_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final SharedPreferences prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: <Override>[
        libraryRepositoryProvider.overrideWithValue(
          SharedPreferencesLibraryRepository(prefs),
        ),
        themePreferencesProvider.overrideWithValue(
          SharedPreferencesThemePreferences(prefs),
        ),
      ],
      child: const RecallApp(),
    ),
  );
}
