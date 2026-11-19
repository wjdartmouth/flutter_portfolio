import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/settings/presentation/widgets/theme_mode_picker.dart';

void main() {
  Future<void> pumpPicker(
    WidgetTester tester, {
    required ThemeData theme,
    ThemeMode value = ThemeMode.system,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 320));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: ThemeModePicker(value: value, onChanged: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('theme mode picker golden — light', (WidgetTester tester) async {
    await pumpPicker(tester, theme: AppTheme.light());
    await expectLater(
      find.byType(ThemeModePicker),
      matchesGoldenFile('goldens/theme_mode_picker_light.png'),
    );
  });

  testWidgets('theme mode picker golden — dark', (WidgetTester tester) async {
    await pumpPicker(tester, theme: AppTheme.dark());
    await expectLater(
      find.byType(ThemeModePicker),
      matchesGoldenFile('goldens/theme_mode_picker_dark.png'),
    );
  });
}
