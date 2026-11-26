import 'package:flutter/material.dart';

import '../../domain/habit.dart';
import '../habits_controller.dart';

/// Floating "{name} deleted." snackbar with Undo.
///
/// Shared by swipe-to-delete on Today and the confirmed delete on habit
/// detail. [index] is the list position to restore, including completion
/// history. Pass the root [ScaffoldMessengerState] so the snackbar survives
/// a route pop.
void showHabitDeletedSnackBar(
  ScaffoldMessengerState messenger, {
  required HabitsController controller,
  required Habit habit,
  int? index,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        content: Text('${habit.name} deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => controller.restoreHabit(habit, index: index),
        ),
      ),
    );
}
