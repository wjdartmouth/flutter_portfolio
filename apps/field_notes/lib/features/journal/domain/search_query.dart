/// Turns what the user typed into a safe FTS5 query.
///
/// Every word becomes a quoted phrase, so FTS operators the user types
/// (`AND`, `OR`, `NOT`, `*`, `:`, `-`, parentheses) are searched as text and a
/// half-typed query never raises a syntax error. The last word matches as a
/// prefix, so results narrow while typing. Words are combined with AND.
abstract final class SearchQuery {
  static final RegExp _word = RegExp(r'[\p{L}\p{N}_]+', unicode: true);

  /// Words in [input], in order, without punctuation.
  static List<String> terms(String input) {
    return <String>[
      for (final RegExpMatch match in _word.allMatches(input)) match.group(0)!,
    ];
  }

  /// The FTS5 MATCH expression for [input], or null when there is nothing to
  /// search for.
  static String? toFts(String input) {
    final List<String> words = terms(input);
    if (words.isEmpty) {
      return null;
    }
    final List<String> parts = <String>[
      for (var i = 0; i < words.length; i++)
        i == words.length - 1 ? '"${words[i]}"*' : '"${words[i]}"',
    ];
    return parts.join(' AND ');
  }
}
