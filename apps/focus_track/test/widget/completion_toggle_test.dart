import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/presentation/widgets/completion_toggle.dart';

void main() {
  testWidgets('announces completion and reports the opposite value on tap', (
    WidgetTester tester,
  ) async {
    var checked = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CompletionToggle(
              completed: checked,
              color: const Color(0xFF1C5A56),
              semanticLabel: 'Mark Morning reading complete',
              onChanged: (bool value) => checked = value,
            ),
          ),
        ),
      ),
    );

    expect(find.byWidgetPredicate((Widget widget) {
      return widget is Semantics &&
          widget.properties.button == true &&
          widget.properties.checked == false;
    }), findsWidgets);

    await tester.tap(find.byType(CompletionToggle));
    await tester.pump();
    expect(checked, isTrue);
  });
}
