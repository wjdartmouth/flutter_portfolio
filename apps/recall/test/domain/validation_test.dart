import 'package:flutter_test/flutter_test.dart';
import 'package:recall/features/library/domain/validation.dart';

void main() {
  test('deck name is required and bounded', () {
    expect(DeckName.validate(''), 'Enter a deck name.');
    expect(DeckName.validate('   '), 'Enter a deck name.');
    expect(DeckName.validate('Algorithms'), isNull);
    expect(DeckName.validate('  Algorithms  '), isNull);
    expect(
      DeckName.validate('a' * (DeckName.maxLength + 1)),
      'Keep the deck name under 60 characters.',
    );
  });

  test('description is optional and bounded', () {
    expect(DeckDescription.validate(''), isNull);
    expect(DeckDescription.validate('Verbs'), isNull);
    expect(
      DeckDescription.validate('a' * (DeckDescription.maxLength + 1)),
      'Keep the description under 160 characters.',
    );
  });

  test('card front and back are required and bounded', () {
    expect(CardText.validateFront(''), 'Enter the front of the card.');
    expect(CardText.validateBack('  '), 'Enter the back of the card.');
    expect(CardText.validateFront('  Stack  '), isNull);
    expect(CardText.validateBack('LIFO'), isNull);
    expect(
      CardText.validateFront('a' * (CardText.maxLength + 1)),
      'Keep the front under 500 characters.',
    );
    expect(
      CardText.validateBack('a' * (CardText.maxLength + 1)),
      'Keep the back under 500 characters.',
    );
  });
}
