import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

Note _note({
  String title = 'Kanji practice',
  String body = 'Review the radicals first.',
  List<Tag> tags = const <Tag>[],
}) {
  return Note(
    id: 'note_1',
    title: title,
    body: body,
    createdAt: DateTime.utc(2026, 12, 17, 9, 30),
    updatedAt: DateTime.utc(2026, 12, 17, 9, 30),
    tags: tags,
  );
}

void main() {
  test('formats title, tags, and body as Markdown', () {
    final String markdown = NoteMarkdown.format(
      _note(
        tags: const <Tag>[
          Tag(id: 't1', name: 'Study'),
          Tag(id: 't2', name: 'Japanese'),
        ],
      ),
    );
    expect(markdown, '''
# Kanji practice

Tags: Study, Japanese

Review the radicals first.
''');
  });

  test('omits the tags line when the note has no tags', () {
    expect(NoteMarkdown.format(_note()), '''
# Kanji practice

Review the radicals first.
''');
  });

  test('omits an empty body', () {
    expect(
      NoteMarkdown.format(
        _note(
          body: '   ',
          tags: const <Tag>[Tag(id: 't1', name: 'Study')],
        ),
      ),
      '''
# Kanji practice

Tags: Study
''',
    );
  });

  test('trims the title and body', () {
    expect(NoteMarkdown.format(_note(title: '  Title  ', body: '  Body  ')), '''
# Title

Body
''');
  });
}
