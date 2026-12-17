import 'package:material_ui/material_ui.dart';

/// Fraunces for titles, Figtree for UI text. Both are the same files FocusTrack and Recall
/// bundles, so the two apps share a type scale without a network font fetch.
abstract final class AppTypography {
  static const String displayFamily = 'Fraunces';
  static const String bodyFamily = 'Figtree';

  static TextTheme textTheme(ColorScheme scheme) {
    final TextStyle display = TextStyle(
      fontFamily: displayFamily,
      color: scheme.onSurface,
      height: 1.15,
      letterSpacing: -0.3,
    );
    final TextStyle body = TextStyle(
      fontFamily: bodyFamily,
      color: scheme.onSurface,
      height: 1.4,
    );
    return TextTheme(
      displayLarge: display.copyWith(fontSize: 52, fontWeight: FontWeight.w600),
      displayMedium: display.copyWith(
        fontSize: 40,
        fontWeight: FontWeight.w600,
      ),
      displaySmall: display.copyWith(fontSize: 34, fontWeight: FontWeight.w600),
      headlineLarge: display.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w600,
      ),
      headlineMedium: display.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: display.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
      titleLarge: display.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.25,
      ),
      titleMedium: body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      titleSmall: body.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      bodyLarge: body.copyWith(fontSize: 16, fontWeight: FontWeight.w400),
      bodyMedium: body.copyWith(fontSize: 14, fontWeight: FontWeight.w400),
      bodySmall: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: body.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
      labelMedium: body.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
      labelSmall: body.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}
