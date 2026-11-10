import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus_track/features/habits/presentation/habit_list_screen.dart';
import 'package:focus_track/features/habits/presentation/widgets/empty_habits.dart';
import 'package:go_router/go_router.dart';

import '../helpers.dart';

void main() {
  testWidgets('shows a real empty state when there are no habits', (WidgetTester tester) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) {
            return const HabitListScreen();
          },
        ),
        GoRoute(
          path: '/habits/new',
          builder: (BuildContext context, GoRouterState state) {
            return const Scaffold(body: Text('New habit form'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(),
        router: router,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EmptyHabits), findsOneWidget);
    expect(find.text('No habits yet'), findsOneWidget);
    expect(find.text('Add a habit'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    await tester.tap(find.text('Add a habit'));
    await tester.pumpAndSettle();
    expect(find.text('New habit form'), findsOneWidget);
  });
}
