import '../domain/library_snapshot.dart';

/// Persistence boundary. Widgets never touch SharedPreferences directly.
abstract class LibraryRepository {
  Future<LibrarySnapshot> load({DateTime? now});

  Future<void> save(LibrarySnapshot snapshot);
}

/// In-memory store for tests and as a simple fake.
class InMemoryLibraryRepository implements LibraryRepository {
  InMemoryLibraryRepository([LibrarySnapshot? snapshot])
    : _snapshot = snapshot ?? const LibrarySnapshot();

  LibrarySnapshot _snapshot;

  @override
  Future<LibrarySnapshot> load({DateTime? now}) async => _snapshot;

  @override
  Future<void> save(LibrarySnapshot snapshot) async {
    _snapshot = snapshot;
  }
}
