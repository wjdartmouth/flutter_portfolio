/// Note and tag field rules. Widgets display these strings; they do not
/// invent their own.
abstract final class NoteTitle {
  static const int maxLength = 120;

  static String? validate(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      return 'Enter a title.';
    }
    if (trimmed.length > maxLength) {
      return 'Keep the title under $maxLength characters.';
    }
    return null;
  }
}

abstract final class NoteBody {
  static const int maxLength = 20000;

  static String? validate(String value) {
    if (value.length > maxLength) {
      return 'Keep the note under $maxLength characters.';
    }
    return null;
  }
}

abstract final class TagName {
  static const int maxLength = 32;

  /// Trims and collapses inner whitespace. A leading "#" is dropped.
  static String normalize(String value) {
    String name = value.trim();
    while (name.startsWith('#')) {
      name = name.substring(1).trim();
    }
    return name.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Case-insensitive key used to match an existing tag.
  static String key(String value) => normalize(value).toLowerCase();

  static String? validate(String value) {
    final String name = normalize(value);
    if (name.isEmpty) {
      return 'Enter a tag name.';
    }
    if (name.length > maxLength) {
      return 'Keep the tag under $maxLength characters.';
    }
    if (name.contains(',')) {
      return 'Tags cannot contain commas.';
    }
    return null;
  }

  /// Removes blanks and duplicates (ignoring case), keeping the first spelling.
  static List<String> dedupe(Iterable<String> names) {
    final Set<String> seen = <String>{};
    final List<String> result = <String>[];
    for (final String raw in names) {
      final String name = normalize(raw);
      if (name.isEmpty || !seen.add(name.toLowerCase())) {
        continue;
      }
      result.add(name);
    }
    return result;
  }
}
