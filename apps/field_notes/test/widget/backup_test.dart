import 'dart:async';
import 'dart:convert';

import 'package:field_notes/features/journal/domain/note.dart';
import 'package:field_notes/features/journal/domain/note_draft.dart';
import 'package:field_notes/features/settings/data/backup_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Future<void> _openBackupsFromSettings(WidgetTester tester) async {
  await openTab(tester, 'Settings');
  await tester.scrollUntilVisible(
    find.byKey(const Key('open-backups')),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.byKey(const Key('open-backups')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('settings opens Backup, which starts with an empty state', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings',
    );
    await _openBackupsFromSettings(tester);

    expect(find.text('Backup'), findsOneWidget);
    expect(find.byKey(const Key('create-backup')), findsOneWidget);
    expect(find.text('No backups yet'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('creating a backup lists it with time, note count, and size', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/backups',
    );
    await journal.repository.createNote(
      const NoteDraft(title: 'One', tagNames: <String>['A']),
    );
    await journal.repository.createNote(const NoteDraft(title: 'Two'));
    final String gone = await journal.repository.createNote(
      const NoteDraft(title: 'Three'),
    );
    await journal.repository.deleteNote(gone);

    await tester.tap(find.byKey(const Key('create-backup')));
    await tester.pumpAndSettle();

    expect(find.text('Backup created.'), findsOneWidget);
    expect(find.text('No backups yet'), findsNothing);
    expect(find.text('1 saved backup, newest first'), findsOneWidget);
    expect(find.text('17 Dec 2026, 09:30'), findsOneWidget);
    expect(find.textContaining('2 notes · 1 deleted · '), findsOneWidget);
    expect(journal.backupStore.names, hasLength(1));

    final String name = journal.backupStore.names.single;
    final Map<String, Object?> json = jsonDecode(
      await journal.backupStore.read(name),
    ) as Map<String, Object?>;
    expect(json['format'], 'fieldnotes-backup');
    expect(json['schema_version'], 4);
    expect(json['notes'], hasLength(3));

    await closeFieldNotes(tester, journal);
  });

  testWidgets('backups are listed newest first', (WidgetTester tester) async {
    final TestJournal journal = await TestJournal.create();
    journal.backupStore
      ..put(
        'older.json',
        (await journal.repository.exportBackup(
          createdAt: DateTime(2026, 12, 20, 8),
        )).encode(),
      )
      ..put(
        'newer.json',
        (await journal.repository.exportBackup(
          createdAt: DateTime(2026, 12, 23, 18, 5),
        )).encode(),
      );
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/settings/backups',
    );

    expect(find.text('2 saved backups, newest first'), findsOneWidget);
    final double newer = tester.getTopLeft(find.text('23 Dec 2026, 18:05')).dy;
    final double older = tester.getTopLeft(find.text('20 Dec 2026, 08:00')).dy;
    expect(newer, lessThan(older));

    await closeFieldNotes(tester, journal);
  });

  testWidgets('restoring a backup asks first, then replaces the journal', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/backups',
    );
    final String keep = await journal.repository.createNote(
      const NoteDraft(title: 'In the backup', body: 'backupword'),
    );
    await tester.tap(find.byKey(const Key('create-backup')));
    await tester.pumpAndSettle();
    final String backupName = journal.backupStore.names.single;

    await journal.repository.deleteNote(keep);
    await journal.repository.createNote(
      const NoteDraft(title: 'Written after', body: 'afterword'),
    );

    await tester.tap(find.byKey(Key('restore-backup-$backupName')));
    await tester.pumpAndSettle();
    expect(find.text('Restore this backup?'), findsOneWidget);
    expect(find.textContaining('replaces the current journal'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      (await journal.repository.watchNotes().first).map((Note n) => n.title),
      <String>['Written after'],
    );

    await tester.tap(find.byKey(Key('restore-backup-$backupName')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-restore-backup')));
    await tester.pumpAndSettle();

    expect(
      find.text('Backup restored. 1 note is in your journal.'),
      findsOneWidget,
    );
    expect(
      (await journal.repository.watchNotes().first).map((Note n) => n.title),
      <String>['In the backup'],
    );
    expect(
      (await journal.repository.watchSearch('backupword').first),
      hasLength(1),
    );
    expect(await journal.repository.watchSearch('afterword').first, isEmpty);

    // The journal tab shows the restored note.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await openTab(tester, 'Notes');
    expect(find.text('In the backup'), findsOneWidget);
    expect(find.text('Written after'), findsNothing);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('an invalid backup shows an error and changes nothing', (
    WidgetTester tester,
  ) async {
    final TestJournal journal = await TestJournal.create();
    await journal.repository.createNote(const NoteDraft(title: 'Keep me'));
    journal.backupStore.put('damaged.json', '{"format": "fieldnotes-backup",');
    await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/settings/backups',
    );

    expect(find.textContaining('Cannot be read'), findsOneWidget);

    await tester.tap(find.byKey(const Key('restore-backup-damaged.json')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-restore-backup')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.text(
          'This backup is not valid JSON. Nothing was changed.',
        ),
      ),
      findsOneWidget,
    );
    expect(
      (await journal.repository.watchNotes().first).map((Note n) => n.title),
      <String>['Keep me'],
    );

    await closeFieldNotes(tester, journal);
  });

  testWidgets('deleting a backup asks first', (WidgetTester tester) async {
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/backups',
    );
    await tester.tap(find.byKey(const Key('create-backup')));
    await tester.pumpAndSettle();
    final String name = journal.backupStore.names.single;

    await tester.tap(find.byKey(Key('delete-backup-$name')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this backup?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(journal.backupStore.names, hasLength(1));

    await tester.tap(find.byKey(Key('delete-backup-$name')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-backup')));
    await tester.pumpAndSettle();

    expect(find.text('Backup deleted.'), findsOneWidget);
    expect(find.text('No backups yet'), findsOneWidget);
    expect(journal.backupStore.names, isEmpty);

    await closeFieldNotes(tester, journal);
  });

  testWidgets('Backup shows loading, then data', (WidgetTester tester) async {
    final _PendingBackupStore store = _PendingBackupStore();
    final TestJournal journal = await TestJournal.create();
    final TestJournal pumped = await pumpFieldNotes(
      tester,
      journal: journal,
      initialLocation: '/settings/backups',
      backupStore: store,
      settle: false,
    );
    expect(find.text('Loading backups'), findsOneWidget);

    store.completer.complete(<StoredBackupFile>[]);
    await tester.pumpAndSettle();
    expect(find.text('No backups yet'), findsOneWidget);

    await closeFieldNotes(tester, pumped);
  });

  testWidgets('Backup shows an error with Try again', (
    WidgetTester tester,
  ) async {
    final InMemoryBackupStore store = InMemoryBackupStore()
      ..listError = StateError('disk');
    final TestJournal journal = await pumpFieldNotes(
      tester,
      initialLocation: '/settings/backups',
      backupStore: store,
    );
    expect(find.text('Could not load backups.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    store.listError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('No backups yet'), findsOneWidget);

    await closeFieldNotes(tester, journal);
  });
}

class _PendingBackupStore extends InMemoryBackupStore {
  final Completer<List<StoredBackupFile>> completer =
      Completer<List<StoredBackupFile>>();

  @override
  Future<List<StoredBackupFile>> list() => completer.future;
}
