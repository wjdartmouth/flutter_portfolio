import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/features/library/presentation/widgets/empty_decks.dart';

import '../helpers.dart';

void main() {
  testWidgets('shows a real empty state when there are no decks', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester);

    expect(find.byType(EmptyDecks), findsOneWidget);
    expect(find.text('No decks yet'), findsOneWidget);
    expect(find.text('Add a deck'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    await tester.tap(find.text('Add a deck'));
    await tester.pumpAndSettle();
    expect(find.text('New deck'), findsOneWidget);
  });
}
