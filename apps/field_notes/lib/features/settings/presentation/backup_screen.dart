import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/note_dates.dart';
import '../../../shared/widgets/status_views.dart';
import '../../journal/domain/journal_backup.dart';
import '../data/backup_service.dart';

/// Saved backups, newest first. Reload by invalidating this provider.
final backupsProvider = FutureProvider.autoDispose<List<BackupEntry>>((
  Ref ref,
) {
  return ref.watch(backupServiceProvider).listBackups();
});

/// Journal backups, at `/settings/backups`. Create backup writes a
/// versioned JSON snapshot to the backups folder. Restore replaces the
/// current journal after a confirmation, and Delete removes a file after a
/// confirmation. A backup that cannot be read is refused with a message and
/// leaves the journal untouched.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<BackupEntry>> backups = ref.watch(backupsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/settings')),
        title: const Text('Backup'),
      ),
      body: backups.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Loading backups'),
        error: (Object error, StackTrace stackTrace) {
          return ErrorView(
            message: 'Could not load backups.',
            onRetry: () => ref.invalidate(backupsProvider),
          );
        },
        data: (List<BackupEntry> entries) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            itemCount: entries.isEmpty ? 3 : entries.length + 2,
            separatorBuilder: (BuildContext context, int index) =>
                SizedBox(height: index == 0 ? 16 : 10),
            itemBuilder: (BuildContext context, int index) {
              if (index == 0) {
                return _CreateBackupCard(
                  busy: _busy,
                  onCreate: _busy ? null : _createBackup,
                );
              }
              if (index == 1) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    entries.isEmpty
                        ? 'Saved backups'
                        : entries.length == 1
                        ? '1 saved backup, newest first'
                        : '${entries.length} saved backups, newest first',
                    style: theme.textTheme.titleMedium,
                  ),
                );
              }
              if (entries.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: MessageView(
                    title: 'No backups yet',
                    body: 'Create a backup to save a copy of every note and tag on this device. You can restore it later.',
                  ),
                );
              }
              return _BackupTile(
                entry: entries[index - 2],
                busy: _busy,
                onRestore: () => _restore(entries[index - 2]),
                onDelete: () => _delete(entries[index - 2]),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _createBackup() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(backupServiceProvider).createBackup();
      ref.invalidate(backupsProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Backup created.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not create the backup.')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _restore(BackupEntry entry) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restore this backup?'),
          content: Text(
            'Restoring the backup from ${NoteDates.full(entry.createdAt)} '
            'replaces the current journal, including notes in Recently '
            'Deleted. Create a backup first if you want to keep what you have '
            'now.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-restore-backup'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final RestoreSummary summary = await ref
          .read(backupServiceProvider)
          .restoreBackup(entry.name);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              summary.noteCount == 1
                  ? 'Backup restored. 1 note is in your journal.'
                  : 'Backup restored. ${summary.noteCount} notes are in your journal.',
            ),
          ),
        );
    } on BackupFormatException catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Could not restore the backup. Nothing was changed.'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(BackupEntry entry) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete this backup?'),
          content: Text(
            'The backup from ${NoteDates.full(entry.createdAt)} will be '
            'removed from this device. Your journal is not changed.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-delete-backup'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(backupServiceProvider).deleteBackup(entry.name);
      ref.invalidate(backupsProvider);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Backup deleted.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the backup.')),
      );
    }
  }
}

class _CreateBackupCard extends StatelessWidget {
  const _CreateBackupCard({required this.busy, required this.onCreate});

  final bool busy;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'A backup is a JSON file with every note, tag, and deleted note, saved in the backups folder on this device. Nothing is uploaded.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('create-backup'),
              onPressed: onCreate,
              icon: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_alt_rounded),
              label: const Text('Create backup'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupTile extends StatelessWidget {
  const _BackupTile({
    required this.entry,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
  });

  final BackupEntry entry;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final int? notes = entry.noteCount;
    final String details = <String>[
      if (notes == null)
        'Cannot be read'
      else
        notes == 1 ? '1 note' : '$notes notes',
      if (entry.deletedNoteCount > 0) '${entry.deletedNoteCount} deleted',
      formatBackupSize(entry.sizeBytes),
    ].join(' · ');

    return Card(
      key: Key('backup-${entry.name}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              NoteDates.full(entry.createdAt),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              details,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: entry.isReadable
                    ? scheme.onSurfaceVariant
                    : scheme.error,
              ),
            ),
            if (!entry.isReadable) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                entry.problem!,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                TextButton(
                  key: Key('restore-backup-${entry.name}'),
                  onPressed: busy ? null : onRestore,
                  child: const Text('Restore'),
                ),
                TextButton(
                  key: Key('delete-backup-${entry.name}'),
                  onPressed: busy ? null : onDelete,
                  child: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "812 B", "48 KB", or "1.2 MB".
String formatBackupSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).round()} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
