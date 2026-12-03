import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/library_snapshot.dart';
import 'library_repository.dart';
import 'sample_library.dart';

/// One JSON document in SharedPreferences.
///
/// The first launch seeds the sample decks. An explicit empty library is kept
/// after that, so deleting every deck stays deleted and the empty state can
/// be shown.
class SharedPreferencesLibraryRepository implements LibraryRepository {
  SharedPreferencesLibraryRepository(this._prefs);

  static const String libraryKey = 'recall.library.v1';
  static const String seededKey = 'recall.library.seeded.v1';

  final SharedPreferences _prefs;

  @override
  Future<LibrarySnapshot> load({DateTime? now}) async {
    final String? raw = _prefs.getString(libraryKey);
    if (raw == null) {
      if (_prefs.getBool(seededKey) == true) {
        return const LibrarySnapshot();
      }
      final LibrarySnapshot samples = buildSampleLibrary(now: now);
      await save(samples);
      return samples;
    }
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Recall library is not a JSON object.');
    }
    return LibrarySnapshot.fromJson(decoded);
  }

  @override
  Future<void> save(LibrarySnapshot snapshot) async {
    await _prefs.setString(libraryKey, jsonEncode(snapshot.toJson()));
    await _prefs.setBool(seededKey, true);
  }
}
