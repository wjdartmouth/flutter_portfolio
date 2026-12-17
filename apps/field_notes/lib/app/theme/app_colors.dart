import 'package:material_ui/material_ui.dart';

/// Forest green and ochre on a cooler notebook paper, so FieldNotes shares
/// the paper-and-ink surfaces of FocusTrack and Recall but reads as a journal:
/// green for ink, ochre for highlights and pins.
abstract final class AppColors {
  static const Color forest = Color(0xFF2F5D50);
  static const Color forestDeep = Color(0xFF14302A);
  static const Color paper = Color(0xFFF4F3ED);
  static const Color ochre = Color(0xFFB7791F);

  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2F5D50),
    onPrimary: Color(0xFFF4F3ED),
    primaryContainer: Color(0xFFD3E4DC),
    onPrimaryContainer: Color(0xFF0E2A23),
    secondary: Color(0xFFB7791F),
    onSecondary: Color(0xFFFFF9EF),
    secondaryContainer: Color(0xFFF6E3BE),
    onSecondaryContainer: Color(0xFF3B2706),
    tertiary: Color(0xFF8A4B3A),
    onTertiary: Color(0xFFFFF7F4),
    tertiaryContainer: Color(0xFFF3D9D0),
    onTertiaryContainer: Color(0xFF35130B),
    error: Color(0xFF9C3D2E),
    onError: Color(0xFFFFF7F5),
    errorContainer: Color(0xFFF8D8D2),
    onErrorContainer: Color(0xFF3E0E08),
    surface: Color(0xFFF4F3ED),
    onSurface: Color(0xFF1B1C19),
    onSurfaceVariant: Color(0xFF4E524C),
    surfaceContainerLowest: Color(0xFFFBFAF6),
    surfaceContainerLow: Color(0xFFEDECE5),
    surfaceContainer: Color(0xFFE6E5DD),
    surfaceContainerHigh: Color(0xFFDFDED5),
    surfaceContainerHighest: Color(0xFFD7D6CD),
    outline: Color(0xFF74786F),
    outlineVariant: Color(0xFFCFD0C6),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF292B27),
    onInverseSurface: Color(0xFFEFEEE8),
    inversePrimary: Color(0xFFA6D0C1),
    surfaceTint: Color(0xFF2F5D50),
  );

  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA6D0C1),
    onPrimary: Color(0xFF0E2A23),
    primaryContainer: Color(0xFF244A3F),
    onPrimaryContainer: Color(0xFFD3E4DC),
    secondary: Color(0xFFE9BE73),
    onSecondary: Color(0xFF3B2706),
    secondaryContainer: Color(0xFF6B4A12),
    onSecondaryContainer: Color(0xFFF6E3BE),
    tertiary: Color(0xFFE8B5A6),
    onTertiary: Color(0xFF35130B),
    tertiaryContainer: Color(0xFF66362A),
    onTertiaryContainer: Color(0xFFF3D9D0),
    error: Color(0xFFE8A399),
    onError: Color(0xFF3E0E08),
    errorContainer: Color(0xFF7A2C22),
    onErrorContainer: Color(0xFFF8D8D2),
    surface: Color(0xFF111614),
    onSurface: Color(0xFFE5E7E1),
    onSurfaceVariant: Color(0xFFB3B8B0),
    surfaceContainerLowest: Color(0xFF0B0F0D),
    surfaceContainerLow: Color(0xFF191F1C),
    surfaceContainer: Color(0xFF1F2623),
    surfaceContainerHigh: Color(0xFF29312D),
    surfaceContainerHighest: Color(0xFF343C38),
    outline: Color(0xFF8E948C),
    outlineVariant: Color(0xFF3D4540),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFE5E7E1),
    onInverseSurface: Color(0xFF1B1C19),
    inversePrimary: Color(0xFF2F5D50),
    surfaceTint: Color(0xFFA6D0C1),
  );
}
