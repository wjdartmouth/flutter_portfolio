import 'package:flutter/foundation.dart';

import 'note.dart';

/// Markers the repository asks SQLite to put around matched words. They are
/// private-use characters, so note text cannot contain them by accident.
const String highlightStart = '\uE000';
const String highlightEnd = '\uE001';

/// A run of text, flagged when it matched the search.
@immutable
class TextSegment {
  const TextSegment(this.text, {this.highlighted = false});

  final String text;
  final bool highlighted;

  @override
  bool operator ==(Object other) =>
      other is TextSegment &&
      other.text == text &&
      other.highlighted == highlighted;

  @override
  int get hashCode => Object.hash(text, highlighted);
}

/// Splits marked-up text from SQLite `highlight()` or `snippet()` into runs.
List<TextSegment> parseHighlights(String marked) {
  final List<TextSegment> segments = <TextSegment>[];
  var index = 0;
  while (index < marked.length) {
    final int start = marked.indexOf(highlightStart, index);
    if (start < 0) {
      _add(segments, marked.substring(index), false);
      break;
    }
    _add(segments, marked.substring(index, start), false);
    final int end = marked.indexOf(highlightEnd, start + 1);
    if (end < 0) {
      _add(segments, marked.substring(start + 1), true);
      break;
    }
    _add(segments, marked.substring(start + 1, end), true);
    index = end + 1;
  }
  return segments;
}

void _add(List<TextSegment> segments, String text, bool highlighted) {
  if (text.isEmpty) {
    return;
  }
  if (segments.isNotEmpty && segments.last.highlighted == highlighted) {
    final TextSegment last = segments.removeLast();
    segments.add(TextSegment(last.text + text, highlighted: highlighted));
    return;
  }
  segments.add(TextSegment(text, highlighted: highlighted));
}

/// One search result: the note plus highlighted title and body excerpt.
@immutable
class SearchHit {
  const SearchHit({
    required this.note,
    required this.title,
    required this.snippet,
  });

  final Note note;
  final List<TextSegment> title;
  final List<TextSegment> snippet;
}
