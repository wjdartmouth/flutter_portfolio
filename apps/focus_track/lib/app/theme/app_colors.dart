import 'package:flutter/material.dart';

import '../../features/habits/domain/habit_accent.dart';

/// Ink, paper, and gold — an academic palette that avoids the default purple seed.
abstract final class AppColors {
  static const Color ink = Color(0xFF1C5A56);
  static const Color inkDeep = Color(0xFF0C2F2C);
  static const Color paper = Color(0xFFF7F3EC);
  static const Color paperSoft = Color(0xFFFBFAF6);
  static const Color gold = Color(0xFF9A6B2F);
  static const Color goldSoft = Color(0xFFE0B36A);

  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1C5A56),
    onPrimary: Color(0xFFF7F3EC),
    primaryContainer: Color(0xFFD5E8E4),
    onPrimaryContainer: Color(0xFF0C2F2C),
    secondary: Color(0xFF9A6B2F),
    onSecondary: Color(0xFFFFF8EE),
    secondaryContainer: Color(0xFFF3E1C4),
    onSecondaryContainer: Color(0xFF3A2508),
    tertiary: Color(0xFF4A5C78),
    onTertiary: Color(0xFFF4F6FA),
    tertiaryContainer: Color(0xFFD9E0EC),
    onTertiaryContainer: Color(0xFF1C2738),
    error: Color(0xFF9C3D2E),
    onError: Color(0xFFFFF7F5),
    errorContainer: Color(0xFFF8D8D2),
    onErrorContainer: Color(0xFF3E0E08),
    surface: Color(0xFFF7F3EC),
    onSurface: Color(0xFF1C1B16),
    onSurfaceVariant: Color(0xFF524C42),
    surfaceContainerLowest: Color(0xFFFBFAF6),
    surfaceContainerLow: Color(0xFFF1EBE1),
    surfaceContainer: Color(0xFFEBE4D8),
    surfaceContainerHigh: Color(0xFFE4DCD0),
    surfaceContainerHighest: Color(0xFFDDD5C8),
    outline: Color(0xFF7A7468),
    outlineVariant: Color(0xFFD4CBBE),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2A2A24),
    onInverseSurface: Color(0xFFF0EBE3),
    inversePrimary: Color(0xFF8FCDC6),
    surfaceTint: Color(0xFF1C5A56),
  );

  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8FCDC6),
    onPrimary: Color(0xFF0C2F2C),
    primaryContainer: Color(0xFF1C5A56),
    onPrimaryContainer: Color(0xFFD5E8E4),
    secondary: Color(0xFFE0B36A),
    onSecondary: Color(0xFF2B1C06),
    secondaryContainer: Color(0xFF6F4A1C),
    onSecondaryContainer: Color(0xFFF8E6C6),
    tertiary: Color(0xFFB4C2D6),
    onTertiary: Color(0xFF1C2738),
    tertiaryContainer: Color(0xFF3A4860),
    onTertiaryContainer: Color(0xFFD9E0EC),
    error: Color(0xFFE8A399),
    onError: Color(0xFF3E0E08),
    errorContainer: Color(0xFF7A2C22),
    onErrorContainer: Color(0xFFF8D8D2),
    surface: Color(0xFF121816),
    onSurface: Color(0xFFE8E4DB),
    onSurfaceVariant: Color(0xFFB8B1A4),
    surfaceContainerLowest: Color(0xFF0C100F),
    surfaceContainerLow: Color(0xFF181F1D),
    surfaceContainer: Color(0xFF1E2623),
    surfaceContainerHigh: Color(0xFF282F2C),
    surfaceContainerHighest: Color(0xFF333A37),
    outline: Color(0xFF9A9386),
    outlineVariant: Color(0xFF3F453F),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE8E4DB),
    onInverseSurface: Color(0xFF1C1B16),
    inversePrimary: Color(0xFF1C5A56),
    surfaceTint: Color(0xFF8FCDC6),
  );

  static Color accent(HabitAccent accent, Brightness brightness) {
    final bool light = brightness == Brightness.light;
    return switch (accent) {
      HabitAccent.teal => light ? const Color(0xFF1C5A56) : const Color(0xFF8FCDC6),
      HabitAccent.amber => light ? const Color(0xFF9A6B2F) : const Color(0xFFE0B36A),
      HabitAccent.terracotta =>
        light ? const Color(0xFF9C4B36) : const Color(0xFFE09A86),
      HabitAccent.slate => light ? const Color(0xFF4A5C78) : const Color(0xFFB4C2D6),
      HabitAccent.olive => light ? const Color(0xFF5A6B38) : const Color(0xFFB7C58A),
    };
  }

  static Color accentContainer(HabitAccent accent, Brightness brightness) {
    final bool light = brightness == Brightness.light;
    return switch (accent) {
      HabitAccent.teal => light ? const Color(0xFFD5E8E4) : const Color(0xFF1C5A56),
      HabitAccent.amber => light ? const Color(0xFFF3E1C4) : const Color(0xFF6F4A1C),
      HabitAccent.terracotta =>
        light ? const Color(0xFFF3D8D0) : const Color(0xFF6B3226),
      HabitAccent.slate => light ? const Color(0xFFD9E0EC) : const Color(0xFF3A4860),
      HabitAccent.olive => light ? const Color(0xFFE2E8C9) : const Color(0xFF3C4A24),
    };
  }
}
