import 'package:field_notes/features/journal/domain/validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NoteTitle', () {
    test('requires text', () {
      expect(NoteTitle.validate(''), 'Enter a title.');
      expect(NoteTitle.validate('   '), 'Enter a title.');
      expect(NoteTitle.validate(' Notes '), isNull);
    });

    test('limits length', () {
      expect(NoteTitle.validate('a' * NoteTitle.maxLength), isNull);
      expect(
        NoteTitle.validate('a' * (NoteTitle.maxLength + 1)),
        'Keep the title under ${NoteTitle.maxLength} characters.',
      );
    });
  });

  group('NoteBody', () {
    test('is optional but bounded', () {
      expect(NoteBody.validate(''), isNull);
      expect(NoteBody.validate('a' * (NoteBody.maxLength + 1)), isNotNull);
    });
  });

  group('TagName', () {
    test('normalizes hashes, spaces, and case', () {
      expect(TagName.normalize('  #Study   method '), 'Study method');
      expect(TagName.key('#STUDY method'), 'study method');
    });

    test('validates', () {
      expect(TagName.validate('#'), 'Enter a tag name.');
      expect(TagName.validate('a,b'), 'Tags cannot contain commas.');
      expect(TagName.validate('x' * 33), isNotNull);
      expect(TagName.validate('ok'), isNull);
    });

    test('dedupes ignoring case and blanks', () {
      expect(
        TagName.dedupe(<String>['Flutter', 'flutter', '', '#', ' Dart ']),
        <String>['Flutter', 'Dart'],
      );
    });
  });
}
