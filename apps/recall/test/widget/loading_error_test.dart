import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:recall/app/router.dart';
import 'package:recall/features/library/data/library_repository.dart';
import 'package:recall/features/library/domain/library_snapshot.dart';

import '../helpers.dart';

class _GateRepository implements LibraryRepository {
  final Completer<LibrarySnapshot> gate = Completer<LibrarySnapshot>();

  @override
  Future<LibrarySnapshot> load({DateTime? now}) => gate.future;

  @override
  Future<void> save(LibrarySnapshot snapshot) async {}
}

class _ThrowingRepository implements LibraryRepository {
  @override
  Future<LibrarySnapshot> load({DateTime? now}) async {
    throw StateError('disk');
  }

  @override
  Future<void> save(LibrarySnapshot snapshot) async {}
}

void main() {
  testWidgets('shows a loading state until the library arrives', (
    WidgetTester tester,
  ) async {
    final _GateRepository repository = _GateRepository();
    final GoRouter router = createRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      testApp(
        overrides: testOverrides(repository: repository),
        router: router,
      ),
    );
    await tester.pump();

    expect(find.text('Loading decks'), findsOneWidget);

    repository.gate.complete(const LibrarySnapshot());
    await tester.pumpAndSettle();
    expect(find.text('Loading decks'), findsNothing);
    expect(find.text('No decks yet'), findsOneWidget);
  });

  testWidgets('shows an error state and can try again', (
    WidgetTester tester,
  ) async {
    await pumpRecall(tester, repository: _ThrowingRepository());

    expect(find.text('Could not load your decks.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load your decks.'), findsOneWidget);
  });
}
