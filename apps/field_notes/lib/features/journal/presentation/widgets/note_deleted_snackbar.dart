import 'package:material_ui/material_ui.dart';

import '../journal_providers.dart';

/// "Note deleted." snackbar with Undo, which clears the note's tombstone.
void showNoteDeletedSnackBar(
  ScaffoldMessengerState messenger, {
  required JournalActions actions,
  required String noteId,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const Key('note-deleted-snackbar'),
        content: const Text('Note deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            actions.restoreNote(noteId);
          },
        ),
      ),
    );
}
