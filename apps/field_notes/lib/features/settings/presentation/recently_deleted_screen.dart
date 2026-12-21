import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/note_dates.dart';
import '../../../shared/widgets/status_views.dart';
import '../../journal/domain/note.dart';
import '../../journal/presentation/journal_providers.dart';

/// Soft-deleted notes, at `/settings/trash`. Restore puts a note back on the
/// journal and in the search index. Permanent delete and Empty trash ask
/// first, then remove the tombstone.
class RecentlyDeletedScreen extends ConsumerWidget {
  const RecentlyDeletedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<Note>> deleted = ref.watch(deletedNotesProvider);

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/settings')),
        title: const Text('Recently Deleted'),
        actions: <Widget>[
          if (deleted.asData?.value.isNotEmpty ?? false)
            TextButton(
              key: const Key('empty-trash'),
              onPressed: () => _emptyTrash(context, ref),
              child: const Text('Empty trash'),
            ),
        ],
      ),
      body: deleted.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Opening Recently Deleted'),
        error: (Object error, StackTrace stackTrace) {
          return ErrorView(
            message: 'Could not open Recently Deleted.',
            onRetry: () => ref.invalidate(deletedNotesProvider),
          );
        },
        data: (List<Note> notes) {
          if (notes.isEmpty) {
            return const MessageView(
              title: 'Trash is empty',
              body:
                  'Notes you delete stay here until you restore them or empty the trash.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            itemCount: notes.length + 1,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    notes.length == 1
                        ? '1 deleted note. Restore it, or delete it forever.'
                        : '${notes.length} deleted notes. Restore one, or delete it forever.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return _DeletedNoteTile(note: notes[index - 1]);
            },
          );
        },
      ),
    );
  }

  Future<void> _emptyTrash(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Empty trash?'),
          content: const Text(
            'Every deleted note will be removed from this device. This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-empty-trash'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Empty trash'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(journalActionsProvider).purgeDeletedNotes();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Trash emptied.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not empty the trash.')),
      );
    }
  }
}

class _DeletedNoteTile extends ConsumerWidget {
  const _DeletedNoteTile({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateTime now = ref.watch(clockProvider)();
    final DateTime deletedAt = note.deletedAt ?? note.updatedAt;
    final String preview = note.preview;

    return Card(
      key: Key('deleted-note-${note.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              note.title,
              style: theme.textTheme.titleLarge,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (preview.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                preview,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Deleted ${NoteDates.label(deletedAt, now)} · ${NoteDates.full(deletedAt)}',
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                TextButton(
                  key: Key('restore-note-${note.id}'),
                  onPressed: () => _restore(context, ref),
                  child: const Text('Restore'),
                ),
                TextButton(
                  key: Key('purge-note-${note.id}'),
                  onPressed: () => _purge(context, ref),
                  child: const Text('Delete forever'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(journalActionsProvider).restoreNote(note.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Note restored.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not restore the note.')),
      );
    }
  }

  Future<void> _purge(BuildContext context, WidgetRef ref) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete forever?'),
          content: Text(
            '"${note.title}" will be removed from this device. This cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-purge-note'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete forever'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(journalActionsProvider).permanentlyDeleteNote(note.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Note deleted forever.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the note.')),
      );
    }
  }
}
