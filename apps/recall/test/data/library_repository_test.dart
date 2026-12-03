import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/data/sample_library.dart';
import 'package:recall/features/library/data/shared_preferences_library_repository.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('first launch seeds decks and a later empty library stays empty', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final SharedPreferencesLibraryRepository repository =
        SharedPreferencesLibraryRepository(prefs);

    final LibrarySnapshot seeded = await repository.load(
      now: DateTime(2026, 12, 3, 9),
    );
    expect(seeded.decks, hasLength(3));
    expect(seeded.cards, hasLength(11));
    expect(seeded.deck(sampleFlutterDeckId)?.name, 'Flutter foundations');
    expect(
      seeded.card('card_ja_check')?.back,
      'I will check.',
    );

    final LibrarySnapshot roundTrip = LibrarySnapshot.fromJson(seeded.toJson());
    expect(roundTrip.card('card_flutter_key')?.front, contains('Key'));
    expect(roundTrip.cards.first.schedule.ease, 2.5);

    await repository.save(const LibrarySnapshot());
    final LibrarySnapshot cleared = await repository.load(
      now: DateTime(2026, 12, 8),
    );
    expect(cleared.decks, isEmpty);
    expect(cleared.cards, isEmpty);

    await prefs.remove(SharedPreferencesLibraryRepository.libraryKey);
    final LibrarySnapshot stillEmpty = await repository.load(
      now: DateTime(2026, 12, 8),
    );
    expect(stillEmpty.isEmpty, isTrue);
  });
}
