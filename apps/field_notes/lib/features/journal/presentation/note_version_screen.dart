import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../shared/utils/note_dates.dart';
import '../../../../shared/widgets/status_views.dart';
import '../domain/note_version.dart';
import 'journal_providers.dart';
import 'note_history_screen.dart';

/// One earlier state of a note, at `/notes/:noteId/history/:versionId`.
/// Shows the full title, body, tags, and pin state, and restores it after a
/// confirmation. Pops with `true` once the version has been restored.
class NoteVersionScreen extends ConsumerWidget {
  const NoteVersionScreen({
    super.key,
    required this.noteId,
    required this.versionId,
  });

  final String noteId;
  final String versionId;

  NoteVersionRef get _ref => (noteId: noteId, versionId: versionId);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<NoteVersion?> version = ref.watch(
      noteVersionProvider(_ref),
    );

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => _back(context)),
        title: const Text('Earlier version'),
      ),
      body: version.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Opening version'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          message: 'Could not open this version.',
          onRetry: () => ref.invalidate(noteVersionProvider(_ref)),
        ),
        data: (NoteVersion? value) {
          if (value == null) {
            return MessageView(
              title: 'Version not found',
              body: 'This version is no longer kept for this note.',
              actionLabel: 'Back to version history',
              onAction: () => _back(context),
            );
          }
          return _VersionBody(noteId: noteId, version: value);
        },
      ),
    );
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/notes/$noteId/history');
    }
  }
}

class _VersionBody extends ConsumerStatefulWidget {
  const _VersionBody({required this.noteId, required this.version});

  final String noteId;
  final NoteVersion version;

  @override
  ConsumerState<_VersionBody> createState() => _VersionBodyState();
}

class _VersionBodyState extends ConsumerState<_VersionBody> {
  bool _restoring = false;

  Future<void> _restore() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Restore this version?'),
          content: const Text('The current note is kept in version history.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('confirm-restore-version'),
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
    setState(() => _restoring = true);
    try {
      await ref
          .read(journalActionsProvider)
          .restoreNoteVersion(widget.noteId, widget.version.id);
    } catch (error) {
      if (mounted) {
        setState(() => _restoring = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not restore this version.')),
        );
      }
      return;
    }
    if (!mounted) {
      return;
    }
    if (context.canPop()) {
      context.pop(true);
    } else {
      context.go('/notes/${widget.noteId}?restored=1');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final NoteVersion version = widget.version;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: <Widget>[
        Text(
          'Saved ${NoteDates.full(version.savedAt)}',
          style: theme.textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          version.title,
          key: const Key('version-title'),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Icon(
              version.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              size: 18,
              color: version.pinned
                  ? scheme.secondary
                  : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              version.pinned ? 'Pinned' : 'Not pinned',
              key: const Key('version-pin-state'),
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (version.body.trim().isEmpty)
          Text(
            'No text in this version.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          )
        else
          SelectableText(
            version.body,
            key: const Key('version-body'),
            style: theme.textTheme.bodyLarge,
          ),
        const SizedBox(height: 20),
        Text('Tags', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (version.tagNames.isEmpty)
          Text(
            'No tags',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              for (final String tag in version.tagNames)
                VersionTagLabel(key: Key('version-tag-$tag'), name: tag),
            ],
          ),
        const SizedBox(height: 28),
        FilledButton.icon(
          key: const Key('restore-version'),
          onPressed: _restoring ? null : _restore,
          icon: const Icon(Icons.restore_rounded),
          label: const Text('Restore this version'),
        ),
      ],
    );
  }
}
