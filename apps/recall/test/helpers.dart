import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:recall/app/app.dart';
import 'package:recall/app/providers.dart';
import 'package:recall/app/router.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';
import 'package:recall/features/settings/data/theme_preferences.dart';

final DateTime testNow = DateTime(2026, 12, 3, 9, 30);

Widget testApp({required List<Override> overrides, GoRouter? router}) {
  return ProviderScope(
    overrides: overrides,
    child: RecallApp(router: router),
  );
}

List<Override> testOverrides({
  LibrarySnapshot? library,
  LibraryRepository? repository,
  ThemeMode themeMode = ThemeMode.light,
  DateTime? now,
}) {
  final DateTime clock = now ?? testNow;
  return <Override>[
    libraryRepositoryProvider.overrideWithValue(
      repository ?? InMemoryLibraryRepository(library),
    ),
    themePreferencesProvider.overrideWithValue(
      InMemoryThemePreferences(themeMode),
    ),
    clockProvider.overrideWithValue(() => clock),
  ];
}

Future<GoRouter> pumpRecall(
  WidgetTester tester, {
  LibrarySnapshot? library,
  LibraryRepository? repository,
  String initialLocation = '/',
  DateTime? now,
}) async {
  final GoRouter router = createRouter(initialLocation: initialLocation);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    testApp(
      overrides: testOverrides(
        library: library,
        repository: repository,
        now: now,
      ),
      router: router,
    ),
  );
  await tester.pumpAndSettle();
  return router;
}
