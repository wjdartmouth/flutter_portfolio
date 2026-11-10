import 'package:flutter/material.dart';

import '../../features/habits/domain/habit_icon_kind.dart';

abstract final class HabitVisuals {
  static IconData icon(HabitIconKind kind) {
    return switch (kind) {
      HabitIconKind.book => Icons.menu_book_rounded,
      HabitIconKind.language => Icons.forum_rounded,
      HabitIconKind.examples => Icons.lightbulb_rounded,
      HabitIconKind.teach => Icons.school_rounded,
      HabitIconKind.reflection => Icons.edit_note_rounded,
      HabitIconKind.focus => Icons.center_focus_strong_rounded,
      HabitIconKind.listen => Icons.headphones_rounded,
      HabitIconKind.walk => Icons.directions_walk_rounded,
    };
  }

  static String label(HabitIconKind kind) {
    return switch (kind) {
      HabitIconKind.book => 'Reading',
      HabitIconKind.language => 'Language',
      HabitIconKind.examples => 'Practice',
      HabitIconKind.teach => 'Teaching',
      HabitIconKind.reflection => 'Reflection',
      HabitIconKind.focus => 'Focus',
      HabitIconKind.listen => 'Listening',
      HabitIconKind.walk => 'Movement',
    };
  }
}
