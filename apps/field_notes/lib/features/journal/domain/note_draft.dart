import 'package:flutter/foundation.dart';

/// What the editor sends to be saved. Tag names are raw user input; the
/// repository normalizes them and reuses an existing tag with the same name.
@immutable
class NoteDraft {
  const NoteDraft({
    required this.title,
    this.body = '',
    this.tagNames = const <String>[],
    this.pinned = false,
  });

  final String title;
  final String body;
  final List<String> tagNames;
  final bool pinned;
}
