import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/note_dates.dart';
import '../../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import '../domain/note_version.dart';
import 'journal_providers.dart';

/// Earlier states of one note, at `/notes/:noteId/history`. A sub-screen of
/// the note editor. Versions are listed newest first; opening one shows it
/// in full and offers to restore it.
///
/// Pops with `true` when a version was restored, so the editor can reload
/// the restored content and confirm it.
class NoteHistoryScreen extends ConsumerWidget {
  const NoteHistoryScreen({super.key, required this.noteId});

  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Note?> note = ref.watch(noteProvider(noteId));
    final AsyncValue<List<NoteVersion>> versions = ref.watch(
      noteVersionsProvider(noteId),
    );

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => _back(context)),
        title: const Text('Version history'),
      ),
      body: note.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Opening version history'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          message: 'Could not open version history.',
          onRetry: () {
            ref.invalidate(noteProvider(noteId));
            ref.invalidate(noteVersionsProvider(noteId));
          },
        ),
        data: (Note? value) {
          if (value == null) {
            return MessageView(
              title: 'Note not found',
              body: 'This note was deleted or does not exist on this device.',
              actionLabel: 'Back to journal',
              onAction: () => context.go('/'),
            );
          }
          return versions.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingView(label: 'Opening version history'),
            error: (Object error, StackTrace stackTrace) => ErrorView(
              message: 'Could not open version history.',
              onRetry: () => ref.invalidate(noteVersionsProvider(noteId)),
            ),
            data: (List<NoteVersion> items) {
              if (items.isEmpty) {
                return const MessageView(
                  title: 'No earlier versions yet.',
                  body: 'A version is saved when you change a note.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                itemCount: items.length + 1,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        items.length == 1
                            ? '1 earlier version of "${value.title}". Open it to read or restore it.'
                            : '${items.length} earlier versions of "${value.title}", newest first. Open one to read or restore it.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return _VersionTile(
                    noteId: noteId,
                    version: items[index - 1],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/notes/$noteId');
    }
  }
}

class _VersionTile extends StatelessWidget {
  const _VersionTile({required this.noteId, required this.version});

  final String noteId;
  final NoteVersion version;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String preview = version.preview;

    return Card(
      key: Key('note-version-${version.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          final bool? restored = await context.push<bool>(
            '/notes/$noteId/history/${version.id}',
          );
          if (restored == true && context.mounted) {
            if (context.canPop()) {
              context.pop(true);
            } else {
              context.go('/notes/$noteId?restored=1');
            }
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Saved ${NoteDates.full(version.savedAt)}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      version.title,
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
                    if (version.tagNames.isNotEmpty ||
                        version.pinned) ...<Widget>[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (version.pinned)
                            Icon(
                              Icons.push_pin_rounded,
                              size: 16,
                              color: scheme.secondary,
                              semanticLabel: 'Pinned',
                            ),
                          for (final String tag in version.tagNames)
                            VersionTagLabel(name: tag),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small squared label for a tag name stored in a version.
class VersionTagLabel extends StatelessWidget {
  const VersionTagLabel({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        name,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
