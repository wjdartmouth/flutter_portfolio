import 'package:field_notes/features/journal/domain/note_sort.dart';
import 'package:field_notes/features/settings/data/sort_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('missing or unknown sort falls back to recently edited', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SharedPreferencesSortPreferences store =
        SharedPreferencesSortPreferences(prefs);
    expect(await store.load(), NoteSort.updated);

    await prefs.setString(SharedPreferencesSortPreferences.key, 'nope');
    expect(await store.load(), NoteSort.updated);
  });

  test('saves and restores each NoteSort value', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SharedPreferencesSortPreferences store =
        SharedPreferencesSortPreferences(prefs);

    for (final NoteSort sort in NoteSort.values) {
      await store.save(sort);
      expect(await store.load(), sort);
      expect(prefs.getString(SharedPreferencesSortPreferences.key), sort.name);
    }
  });

  test('in-memory preferences keep the last saved sort', () async {
    final InMemorySortPreferences store = InMemorySortPreferences();
    expect(await store.load(), NoteSort.updated);
    await store.save(NoteSort.title);
    expect(await store.load(), NoteSort.title);
  });
}
