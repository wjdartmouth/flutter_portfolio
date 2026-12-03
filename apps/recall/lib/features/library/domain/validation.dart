/// Deck and card field rules. Widgets display these strings; they do not
/// invent their own.
abstract final class DeckName {
  static const int maxLength = 60;

  static String? validate(String value) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      return 'Enter a deck name.';
    }
    if (trimmed.length > maxLength) {
      return 'Keep the deck name under $maxLength characters.';
    }
    return null;
  }
}

abstract final class DeckDescription {
  static const int maxLength = 160;

  static String? validate(String value) {
    final String trimmed = value.trim();
    if (trimmed.length > maxLength) {
      return 'Keep the description under $maxLength characters.';
    }
    return null;
  }
}

abstract final class CardText {
  static const int maxLength = 500;

  static String? validateFront(String value) => _validate(value, 'front');

  static String? validateBack(String value) => _validate(value, 'back');

  static String? _validate(String value, String side) {
    final String trimmed = value.trim();
    if (trimmed.isEmpty) {
      return 'Enter the $side of the card.';
    }
    if (trimmed.length > maxLength) {
      return 'Keep the $side under $maxLength characters.';
    }
    return null;
  }
}
