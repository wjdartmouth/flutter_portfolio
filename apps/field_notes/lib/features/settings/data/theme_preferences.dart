import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ThemePreferences {
  Future<ThemeMode> load();

  Future<void> save(ThemeMode mode);
}

class InMemoryThemePreferences implements ThemePreferences {
  InMemoryThemePreferences([this._mode = ThemeMode.system]);

  ThemeMode _mode;

  @override
  Future<ThemeMode> load() async => _mode;

  @override
  Future<void> save(ThemeMode mode) async {
    _mode = mode;
  }
}

class SharedPreferencesThemePreferences implements ThemePreferences {
  SharedPreferencesThemePreferences(this._prefs);

  static const String key = 'field_notes.theme_mode.v1';

  final SharedPreferences _prefs;

  @override
  Future<ThemeMode> load() async {
    return switch (_prefs.getString(key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  @override
  Future<void> save(ThemeMode mode) async {
    await _prefs.setString(key, mode.name);
  }
}
