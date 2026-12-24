import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../journal/data/journal_repository.dart';
import '../../journal/domain/journal_backup.dart';
import 'backup_store.dart';

/// One saved backup as the Backup screen lists it.
@immutable
class BackupEntry {
  const BackupEntry({
    required this.name,
    required this.createdAt,
    required this.sizeBytes,
    this.noteCount,
    this.deletedNoteCount = 0,
    this.problem,
  });

  final String name;

  /// When the backup was made. For a file that cannot be read, the time the
  /// file was last modified.
  final DateTime createdAt;
  final int sizeBytes;

  /// Live notes in the backup, or null when the file cannot be read.
  final int? noteCount;
  final int deletedNoteCount;

  /// Why the file cannot be restored, or null when it is a valid backup.
  final String? problem;

  bool get isReadable => problem == null;
}

/// What restoring a backup put back.
@immutable
class RestoreSummary {
  const RestoreSummary({required this.noteCount, required this.tagCount});

  final int noteCount;
  final int tagCount;
}

/// Journal backups: creates, lists, restores, and deletes backup files.
///
/// Snapshots come from and go back to [JournalRepository]; files go through
/// [BackupStore]. Validation lives in [JournalBackup.decode] and runs before
/// anything is written to the database, so a bad file changes nothing.
class BackupService {
  BackupService({
    required this._repository,
    required this._store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final JournalRepository _repository;
  final BackupStore _store;
  final DateTime Function() _clock;

  /// Writes a snapshot of the whole journal and returns its list entry.
  Future<BackupEntry> createBackup() async {
    final DateTime now = _clock();
    final JournalBackup backup = await _repository.exportBackup(createdAt: now);
    final String contents = backup.encode();
    final String name = await _store.write(_filePrefix(now), contents);
    return BackupEntry(
      name: name,
      createdAt: backup.createdAt,
      sizeBytes: utf8.encode(contents).length,
      noteCount: backup.liveNoteCount,
      deletedNoteCount: backup.deletedNoteCount,
    );
  }

  /// Saved backups, newest first. A file that cannot be read is still listed,
  /// marked with its [BackupEntry.problem], so it can be deleted.
  Future<List<BackupEntry>> listBackups() async {
    final List<StoredBackupFile> files = await _store.list();
    final List<BackupEntry> entries = <BackupEntry>[
      for (final StoredBackupFile file in files) _describe(file),
    ];
    entries.sort((BackupEntry a, BackupEntry b) {
      final int byTime = b.createdAt.compareTo(a.createdAt);
      return byTime != 0 ? byTime : b.name.compareTo(a.name);
    });
    return entries;
  }

  BackupEntry _describe(StoredBackupFile file) {
    try {
      final JournalBackup backup = JournalBackup.decode(file.contents);
      return BackupEntry(
        name: file.name,
        createdAt: backup.createdAt.toLocal(),
        sizeBytes: file.sizeBytes,
        noteCount: backup.liveNoteCount,
        deletedNoteCount: backup.deletedNoteCount,
      );
    } on BackupFormatException catch (error) {
      return BackupEntry(
        name: file.name,
        createdAt: file.modifiedAt,
        sizeBytes: file.sizeBytes,
        problem: error.message,
      );
    }
  }

  /// Reads and validates the backup named [name], then replaces the journal
  /// with it. Throws [BackupFormatException] without changing any data when
  /// the file is not a valid backup.
  Future<RestoreSummary> restoreBackup(String name) async {
    final String contents;
    try {
      contents = await _store.read(name);
    } on Exception {
      throw const BackupFormatException(
        'This backup could not be opened. Nothing was changed.',
      );
    }
    final JournalBackup backup = JournalBackup.decode(contents);
    await _repository.restoreBackup(backup);
    return RestoreSummary(
      noteCount: backup.liveNoteCount,
      tagCount: backup.tags
          .where((BackupTag tag) => tag.deletedAt == null)
          .length,
    );
  }

  Future<void> deleteBackup(String name) => _store.delete(name);

  /// `fieldnotes-backup-20261224-093015`, in local time.
  static String _filePrefix(DateTime time) {
    final DateTime t = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'fieldnotes-backup-${t.year}'
        '${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }
}
