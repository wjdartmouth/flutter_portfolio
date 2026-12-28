import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/theme/theme_controller.dart';
import '../../journal/domain/note_sort.dart';
import '../../journal/presentation/journal_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final ThemeMode mode = ref
        .watch(themeControllerProvider)
        .maybeWhen(
          data: (ThemeMode value) => value,
          orElse: () => ThemeMode.system,
        );
    final AsyncValue<JournalStats> stats = ref.watch(journalStatsProvider);
    final int schemaVersion = ref.watch(schemaVersionProvider);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: <Widget>[
            Text('Settings', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 20),
            Text('Appearance', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Notebook paper in light, ink in dark, or follow the system. Your choice is kept on this device.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<ThemeMode>(
              key: const Key('theme-mode'),
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto_outlined),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode_outlined),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode_outlined),
                ),
              ],
              selected: <ThemeMode>{mode},
              showSelectedIcon: false,
              onSelectionChanged: (Set<ThemeMode> values) {
                ref
                    .read(themeControllerProvider.notifier)
                    .setMode(values.first);
              },
            ),
            const SizedBox(height: 36),
            Text('Storage', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Notes and tags live in a SQLite database on this device. Nothing is uploaded.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: stats.when(
                  skipLoadingOnReload: true,
                  loading: () => const Text('Reading storage'),
                  error: (Object error, StackTrace stackTrace) =>
                      const Text('Could not read storage.'),
                  data: (JournalStats value) => Column(
                    children: <Widget>[
                      _StatRow(label: 'Notes', value: '${value.noteCount}'),
                      _StatRow(label: 'Tags', value: '${value.tagCount}'),
                      _StatRow(
                        label: 'Deleted notes kept for undo',
                        value: '${value.deletedNoteCount}',
                      ),
                      const _DatabaseSizeRow(),
                      _StatRow(
                        label: 'Schema version',
                        value: 'v$schemaVersion',
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const _RebuildSearchIndexTile(),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                key: const Key('open-recently-deleted'),
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Recently Deleted'),
                subtitle: stats.maybeWhen(
                  data: (JournalStats value) => Text(
                    value.deletedNoteCount == 0
                        ? 'Trash is empty'
                        : value.deletedNoteCount == 1
                        ? '1 note can be restored or deleted forever'
                        : '${value.deletedNoteCount} notes can be restored or deleted forever',
                  ),
                  orElse: () => const Text('Restore a note or empty the trash'),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/settings/trash'),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                key: const Key('open-backups'),
                leading: const Icon(Icons.save_alt_rounded),
                title: const Text('Backup'),
                subtitle: const Text(
                  'Save a copy of your journal, or restore one',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/settings/backups'),
              ),
            ),
            const SizedBox(height: 36),
            Text('About', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'FieldNotes is an offline-first learning journal built to show a local database with Drift, a repository layer, tags, and SQLite full-text search. Deleting a note keeps it as a hidden record, which is also what a later sync would need to tell other devices. Recently Deleted lets you restore that record or remove it for good.',
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _RebuildSearchIndexTile extends ConsumerStatefulWidget {
  const _RebuildSearchIndexTile();

  @override
  ConsumerState<_RebuildSearchIndexTile> createState() =>
      _RebuildSearchIndexTileState();
}

class _RebuildSearchIndexTileState
    extends ConsumerState<_RebuildSearchIndexTile> {
  bool _busy = false;

  Future<void> _rebuild() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final int indexed = await ref
          .read(journalActionsProvider)
          .rebuildSearchIndex();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            indexed == 1
                ? 'Search index rebuilt. Indexed 1 note.'
                : 'Search index rebuilt. Indexed $indexed notes.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not rebuild the search index.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        key: const Key('rebuild-search-index'),
        leading: const Icon(Icons.manage_search_rounded),
        title: const Text('Rebuild search index'),
        subtitle: const Text(
          'Rewrite the full-text index from the notes and tags on this device',
        ),
        trailing: _busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded),
        onTap: _busy ? null : _rebuild,
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _DatabaseSizeRow extends ConsumerStatefulWidget {
  const _DatabaseSizeRow();

  @override
  ConsumerState<_DatabaseSizeRow> createState() => _DatabaseSizeRowState();
}

class _DatabaseSizeRowState extends ConsumerState<_DatabaseSizeRow> {
  late final Future<int?> _size = ref.read(databaseSizeProvider)();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int?>(
      future: _size,
      builder: (BuildContext context, AsyncSnapshot<int?> snapshot) {
        final int? bytes = snapshot.data;
        return _StatRow(
          label: 'Database size',
          value: bytes == null ? '—' : formatBytes(bytes),
        );
      },
    );
  }
}

/// "812 B", "48 KB", or "1.2 MB".
String formatBytes(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).round()} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
