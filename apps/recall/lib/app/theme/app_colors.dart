import 'package:material_ui/material_ui.dart';

/// Indigo and persimmon on the same warm paper FocusTrack uses, so the apps
/// share a surface and differ in accent.
abstract final class AppColors {
  static const Color indigo = Color(0xFF2C3A78);
  static const Color indigoDeep = Color(0xFF141A38);
  static const Color paper = Color(0xFFF6F4EF);
  static const Color persimmon = Color(0xFFC4552A);

  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2C3A78),
    onPrimary: Color(0xFFF6F4EF),
    primaryContainer: Color(0xFFD9DEF2),
    onPrimaryContainer: Color(0xFF141A38),
    secondary: Color(0xFFC4552A),
    onSecondary: Color(0xFFFFF7F3),
    secondaryContainer: Color(0xFFF8D7C8),
    onSecondaryContainer: Color(0xFF3D1608),
    tertiary: Color(0xFF3E6B62),
    onTertiary: Color(0xFFF4FAF8),
    tertiaryContainer: Color(0xFFD4E8E2),
    onTertiaryContainer: Color(0xFF10241F),
    error: Color(0xFF9C3D2E),
    onError: Color(0xFFFFF7F5),
    errorContainer: Color(0xFFF8D8D2),
    onErrorContainer: Color(0xFF3E0E08),
    surface: Color(0xFFF6F4EF),
    onSurface: Color(0xFF1C1B18),
    onSurfaceVariant: Color(0xFF524C48),
    surfaceContainerLowest: Color(0xFFFBF9F6),
    surfaceContainerLow: Color(0xFFF0EDE7),
    surfaceContainer: Color(0xFFE9E5DE),
    surfaceContainerHigh: Color(0xFFE2DDD6),
    surfaceContainerHighest: Color(0xFFDAD5CD),
    outline: Color(0xFF7A746E),
    outlineVariant: Color(0xFFD4CEC6),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2A2926),
    onInverseSurface: Color(0xFFF1EEE8),
    inversePrimary: Color(0xFFB7C2F0),
    surfaceTint: Color(0xFF2C3A78),
  );

  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFB7C2F0),
    onPrimary: Color(0xFF141A38),
    primaryContainer: Color(0xFF2C3A78),
    onPrimaryContainer: Color(0xFFD9DEF2),
    secondary: Color(0xFFF0A58A),
    onSecondary: Color(0xFF3D1608),
    secondaryContainer: Color(0xFF7A3820),
    onSecondaryContainer: Color(0xFFF8D7C8),
    tertiary: Color(0xFFB7D4CB),
    onTertiary: Color(0xFF10241F),
    tertiaryContainer: Color(0xFF2A4A43),
    onTertiaryContainer: Color(0xFFD4E8E2),
    error: Color(0xFFE8A399),
    onError: Color(0xFF3E0E08),
    errorContainer: Color(0xFF7A2C22),
    onErrorContainer: Color(0xFFF8D8D2),
    surface: Color(0xFF12141C),
    onSurface: Color(0xFFE8E6E1),
    onSurfaceVariant: Color(0xFFB8B3AC),
    surfaceContainerLowest: Color(0xFF0C0E14),
    surfaceContainerLow: Color(0xFF1A1D28),
    surfaceContainer: Color(0xFF202433),
    surfaceContainerHigh: Color(0xFF2A2E3E),
    surfaceContainerHighest: Color(0xFF35394A),
    outline: Color(0xFF9A958E),
    outlineVariant: Color(0xFF3F4352),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE8E6E1),
    onInverseSurface: Color(0xFF1C1B18),
    inversePrimary: Color(0xFF2C3A78),
    surfaceTint: Color(0xFFB7C2F0),
  );
}
