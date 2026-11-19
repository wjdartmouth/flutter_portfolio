import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('theme animation is enabled by default', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(testApp(overrides: testOverrides()));
    await tester.pumpAndSettle();

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.themeAnimationDuration, const Duration(milliseconds: 450));
    expect(app.themeAnimationCurve, Curves.easeInOutCubic);
  });

  testWidgets('theme changes instantly when Reduce Motion is on', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(testApp(overrides: testOverrides()));
    // The today list still schedules a 900ms entrance timer even when
    // animations are disabled, and pumpAndSettle will not drain it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));

    final MaterialApp app = tester.widget<MaterialApp>(
      find.byType(MaterialApp),
    );
    expect(app.themeAnimationDuration, Duration.zero);
  });
}
