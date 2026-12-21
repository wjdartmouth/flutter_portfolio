import 'package:shared_preferences/shared_preferences.dart';

import '../../journal/domain/note_sort.dart';

/// Where the note list's sort order is kept between launches.
abstract class SortPreferences {
  Future<NoteSort> load();

  Future<void> save(NoteSort sort);
}

class InMemorySortPreferences implements SortPreferences {
  InMemorySortPreferences([this._sort = NoteSort.updated]);

  NoteSort _sort;

  @override
  Future<NoteSort> load() async => _sort;

  @override
  Future<void> save(NoteSort sort) async {
    _sort = sort;
  }
}

class SharedPreferencesSortPreferences implements SortPreferences {
  SharedPreferencesSortPreferences(this._prefs);

  static const String key = 'field_notes.note_sort.v1';

  final SharedPreferences _prefs;

  @override
  Future<NoteSort> load() async {
    return switch (_prefs.getString(key)) {
      'created' => NoteSort.created,
      'title' => NoteSort.title,
      'updated' => NoteSort.updated,
      _ => NoteSort.updated,
    };
  }

  @override
  Future<void> save(NoteSort sort) async {
    await _prefs.setString(key, sort.name);
  }
}
