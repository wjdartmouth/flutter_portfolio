import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../../features/settings/data/theme_preferences.dart';

final themeControllerProvider =
    AsyncNotifierProvider<ThemeController, ThemeMode>(ThemeController.new);

class ThemeController extends AsyncNotifier<ThemeMode> {
  ThemePreferences get _prefs => ref.read(themePreferencesProvider);

  @override
  Future<ThemeMode> build() => _prefs.load();

  Future<void> setMode(ThemeMode mode) async {
    state = AsyncData<ThemeMode>(mode);
    await _prefs.save(mode);
  }
}
