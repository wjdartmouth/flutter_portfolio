import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One backup file as stored, before its contents are parsed.
@immutable
class StoredBackupFile {
  const StoredBackupFile({
    required this.name,
    required this.contents,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final String name;
  final String contents;

  /// Size of the stored file in bytes.
  final int sizeBytes;

  /// Used for ordering only when the contents cannot be parsed.
  final DateTime modifiedAt;
}

/// File storage for journal backups, kept behind an interface so tests can
/// use [InMemoryBackupStore] instead of the documents directory.
abstract class BackupStore {
  /// Writes [contents] to a new file and returns its name. The name starts
  /// with [namePrefix] and ends in `.json`.
  Future<String> write(String namePrefix, String contents);

  /// Every stored backup file, in no particular order.
  Future<List<StoredBackupFile>> list();

  /// Contents of one backup file.
  Future<String> read(String name);

  Future<void> delete(String name);
}

/// Stores backups as JSON files in a `backups` folder inside the app
/// documents directory.
class DocumentsBackupStore implements BackupStore {
  DocumentsBackupStore({Future<Directory> Function()? documentsDirectory})
    : _documentsDirectory =
          documentsDirectory ?? getApplicationDocumentsDirectory;

  static const String folderName = 'backups';

  final Future<Directory> Function() _documentsDirectory;

  Future<Directory> _folder() async {
    final Directory docs = await _documentsDirectory();
    final Directory folder = Directory('${docs.path}/$folderName');
    if (!folder.existsSync()) {
      await folder.create(recursive: true);
    }
    return folder;
  }

  File _file(Directory folder, String name) {
    if (name.contains('/') || name.contains(r'\') || name.startsWith('.')) {
      throw ArgumentError.value(name, 'name', 'Not a backup file name.');
    }
    return File('${folder.path}/$name');
  }

  @override
  Future<String> write(String namePrefix, String contents) async {
    final Directory folder = await _folder();
    var name = '$namePrefix.json';
    for (var i = 2; File('${folder.path}/$name').existsSync(); i++) {
      name = '$namePrefix-$i.json';
    }
    // Write beside the target, then rename, so a crash mid-write never
    // leaves a half-written backup in the list.
    final File temp = File('${folder.path}/.$name.tmp');
    await temp.writeAsString(contents, flush: true);
    await temp.rename('${folder.path}/$name');
    return name;
  }

  @override
  Future<List<StoredBackupFile>> list() async {
    final Directory folder = await _folder();
    final List<StoredBackupFile> files = <StoredBackupFile>[];
    await for (final FileSystemEntity entity in folder.list()) {
      if (entity is! File || !entity.path.endsWith('.json')) {
        continue;
      }
      final FileStat stat = await entity.stat();
      String contents;
      try {
        contents = await entity.readAsString();
      } on FileSystemException {
        contents = '';
      } on FormatException {
        // Not UTF-8. Listed as unreadable so it can still be deleted.
        contents = '';
      }
      files.add(
        StoredBackupFile(
          name: entity.uri.pathSegments.last,
          contents: contents,
          sizeBytes: stat.size,
          modifiedAt: stat.modified,
        ),
      );
    }
    return files;
  }

  @override
  Future<String> read(String name) async {
    final Directory folder = await _folder();
    return _file(folder, name).readAsString();
  }

  @override
  Future<void> delete(String name) async {
    final Directory folder = await _folder();
    final File file = _file(folder, name);
    if (file.existsSync()) {
      await file.delete();
    }
  }
}

/// [BackupStore] held in memory, for tests.
class InMemoryBackupStore implements BackupStore {
  InMemoryBackupStore({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final Map<String, String> _files = <String, String>{};
  final Map<String, DateTime> _modified = <String, DateTime>{};

  /// When set, [list] throws this instead of returning files.
  Object? listError;

  /// Names of stored files.
  Iterable<String> get names => _files.keys;

  /// Puts a file in place directly, for example a damaged backup.
  void put(String name, String contents, {DateTime? modifiedAt}) {
    _files[name] = contents;
    _modified[name] = modifiedAt ?? _clock();
  }

  @override
  Future<String> write(String namePrefix, String contents) async {
    var name = '$namePrefix.json';
    for (var i = 2; _files.containsKey(name); i++) {
      name = '$namePrefix-$i.json';
    }
    put(name, contents);
    return name;
  }

  @override
  Future<List<StoredBackupFile>> list() async {
    final Object? error = listError;
    if (error != null) {
      throw error;
    }
    return <StoredBackupFile>[
      for (final MapEntry<String, String> entry in _files.entries)
        StoredBackupFile(
          name: entry.key,
          contents: entry.value,
          sizeBytes: utf8.encode(entry.value).length,
          modifiedAt: _modified[entry.key]!,
        ),
    ];
  }

  @override
  Future<String> read(String name) async {
    final String? contents = _files[name];
    if (contents == null) {
      throw StateError('Backup $name not found.');
    }
    return contents;
  }

  @override
  Future<void> delete(String name) async {
    _files.remove(name);
    _modified.remove(name);
  }
}
