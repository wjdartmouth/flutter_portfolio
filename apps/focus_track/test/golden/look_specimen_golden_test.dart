import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/app/theme/app_theme.dart';
import 'package:focus_track/features/settings/presentation/widgets/look_specimen.dart';

void main() {
  Future<void> pumpSpecimen(
    WidgetTester tester, {
    required ThemeData theme,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: LookSpecimen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('look specimen golden — light', (WidgetTester tester) async {
    await pumpSpecimen(tester, theme: AppTheme.light());
    await expectLater(
      find.byType(LookSpecimen),
      matchesGoldenFile('goldens/look_specimen_light.png'),
    );
  });

  testWidgets('look specimen golden — dark', (WidgetTester tester) async {
    await pumpSpecimen(tester, theme: AppTheme.dark());
    await expectLater(
      find.byType(LookSpecimen),
      matchesGoldenFile('goldens/look_specimen_dark.png'),
    );
  });
}
