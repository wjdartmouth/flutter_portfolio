import 'package:field_notes/features/journal/domain/search_hit.dart';
import 'package:field_notes/features/journal/domain/search_query.dart';
import 'package:field_notes/shared/utils/note_dates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SearchQuery', () {
    test('quotes words and prefixes the last one', () {
      expect(SearchQuery.toFts('spaced rep'), '"spaced" AND "rep"*');
      expect(SearchQuery.toFts('one'), '"one"*');
    });

    test('drops FTS syntax and returns null without words', () {
      expect(SearchQuery.toFts('a AND "b('), '"a" AND "AND" AND "b"*');
      expect(SearchQuery.toFts('  -- '), isNull);
      expect(SearchQuery.toFts(''), isNull);
    });

    test('keeps Japanese words', () {
      expect(SearchQuery.terms('敬語 と 謙譲語'), <String>['敬語', 'と', '謙譲語']);
    });
  });

  group('parseHighlights', () {
    test('splits marked runs', () {
      final List<TextSegment> segments = parseHighlights(
        'The ${highlightStart}local$highlightEnd database',
      );
      expect(segments, <TextSegment>[
        const TextSegment('The '),
        const TextSegment('local', highlighted: true),
        const TextSegment(' database'),
      ]);
    });

    test('handles text without markers and an unclosed marker', () {
      expect(parseHighlights('plain'), <TextSegment>[
        const TextSegment('plain'),
      ]);
      expect(parseHighlights(''), isEmpty);
      expect(parseHighlights('a ${highlightStart}b'), <TextSegment>[
        const TextSegment('a '),
        const TextSegment('b', highlighted: true),
      ]);
    });
  });

  group('NoteDates', () {
    final DateTime now = DateTime(2026, 12, 17, 9, 30);

    test('labels today, yesterday, this year, and older', () {
      expect(NoteDates.label(DateTime(2026, 12, 17, 1), now), 'Today');
      expect(NoteDates.label(DateTime(2026, 12, 16, 23), now), 'Yesterday');
      expect(NoteDates.label(DateTime(2026, 12, 3), now), '3 Dec');
      expect(NoteDates.label(DateTime(2025, 11, 30), now), '30 Nov 2025');
    });

    test('formats a full timestamp', () {
      expect(NoteDates.full(DateTime(2026, 12, 3, 9, 5)), '3 Dec 2026, 09:05');
    });
  });
}
