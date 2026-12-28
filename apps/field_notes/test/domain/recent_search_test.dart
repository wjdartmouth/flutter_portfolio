import 'package:field_notes/features/journal/domain/recent_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalize trims and collapses whitespace', () {
    expect(RecentSearch.normalize('  Kanji   practice  '), 'Kanji practice');
    expect(RecentSearch.normalize('   '), '');
  });

  test('key is the lower-cased normalized query', () {
    expect(RecentSearch.key('  Kanji   Practice '), 'kanji practice');
    expect(RecentSearch.key('\n'), '');
  });
}
