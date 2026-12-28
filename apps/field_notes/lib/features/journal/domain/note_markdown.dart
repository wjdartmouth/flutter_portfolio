import 'note.dart';

/// Formats a note as Markdown for the clipboard.
///
/// The title becomes a heading, tags (when present) sit on the next line,
/// and the body follows after a blank line. Empty sections are omitted.
abstract final class NoteMarkdown {
  static String format(Note note) {
    final String title = note.title.trim();
    final String body = note.body.trim();
    final List<String> tags = <String>[
      for (final Tag tag in note.tags)
        if (tag.name.trim().isNotEmpty) tag.name.trim(),
    ];

    final StringBuffer out = StringBuffer();
    if (title.isNotEmpty) {
      out.write('# $title');
    }
    if (tags.isNotEmpty) {
      if (out.isNotEmpty) {
        out.writeln();
        out.writeln();
      }
      out.write('Tags: ${tags.join(', ')}');
    }
    if (body.isNotEmpty) {
      if (out.isNotEmpty) {
        out.writeln();
        out.writeln();
      }
      out.write(body);
    }
    if (out.isNotEmpty) {
      out.writeln();
    }
    return out.toString();
  }
}
