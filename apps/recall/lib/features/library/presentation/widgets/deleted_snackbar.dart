import 'package:material_ui/material_ui.dart';

import '../library_controller.dart';

/// Floating "{name} deleted." snackbar with Undo.
///
/// Pass the root [ScaffoldMessengerState] so the snackbar survives a route pop.
void showDeckDeletedSnackBar(
  ScaffoldMessengerState messenger, {
  required LibraryController controller,
  required DeckDeletion deletion,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        content: Text('${deletion.deck.name} deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            controller.restoreDeck(deletion);
          },
        ),
      ),
    );
}

/// "Card deleted." snackbar with Undo. Restores the card and its records.
void showCardDeletedSnackBar(
  ScaffoldMessengerState messenger, {
  required LibraryController controller,
  required CardDeletion deletion,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        content: const Text('Card deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            controller.restoreCard(deletion);
          },
        ),
      ),
    );
}
