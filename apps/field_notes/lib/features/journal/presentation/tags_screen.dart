import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import '../domain/validation.dart';
import 'journal_providers.dart';

class TagsScreen extends ConsumerWidget {
  const TagsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<List<TagWithCount>> tags = ref.watch(tagsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Tags', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Open a tag to see its notes. Rename or delete a tag from its menu.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: tags.when(
                skipLoadingOnReload: true,
                loading: () => const LoadingView(label: 'Loading tags'),
                error: (Object error, StackTrace stackTrace) {
                  return ErrorView(
                    message: 'Could not load your tags.',
                    onRetry: () => ref.invalidate(tagsProvider),
                  );
                },
                data: (List<TagWithCount> items) {
                  if (items.isEmpty) {
                    return const MessageView(
                      title: 'No tags yet',
                      body: 'Tags you add to a note appear here.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
                    itemCount: items.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const Divider(indent: 56),
                    itemBuilder: (BuildContext context, int index) {
                      return _TagTile(item: items[index]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TagAction { rename, delete }

class _TagTile extends ConsumerWidget {
  const _TagTile({required this.item});

  final TagWithCount item;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _RenameTagDialog(initial: item.tag.name),
    );
    if (name == null || !context.mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(journalActionsProvider).renameTag(item.tag.id, name);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Tag saved as "${TagName.normalize(name)}".')),
        );
    } on ArgumentError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('${error.message}')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not rename the tag.')),
      );
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final String count = item.noteCount == 1
        ? '1 note'
        : '${item.noteCount} notes';
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Delete "${item.tag.name}"?'),
          content: Text(
            item.noteCount == 0
                ? 'The tag will be removed.'
                : 'The tag will be removed from $count. The notes themselves stay.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('confirm-delete-tag'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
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
      await ref.read(journalActionsProvider).deleteTag(item.tag.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('"${item.tag.name}" deleted.')));
    } catch (error) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete the tag.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String count = item.noteCount == 1
        ? '1 note'
        : '${item.noteCount} notes';
    return ListTile(
      key: Key('tag-${item.tag.id}'),
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        child: const Icon(Icons.sell_outlined, size: 20),
      ),
      title: Text(item.tag.name, style: theme.textTheme.titleMedium),
      subtitle: Text(count),
      onTap: () => context.go('/tags/${item.tag.id}'),
      trailing: PopupMenuButton<_TagAction>(
        key: Key('tag-menu-${item.tag.name}'),
        tooltip: 'Manage tag ${item.tag.name}',
        onSelected: (_TagAction action) {
          switch (action) {
            case _TagAction.rename:
              _rename(context, ref);
            case _TagAction.delete:
              _delete(context, ref);
          }
        },
        itemBuilder: (BuildContext context) {
          return const <PopupMenuEntry<_TagAction>>[
            PopupMenuItem<_TagAction>(
              value: _TagAction.rename,
              child: Text('Rename'),
            ),
            PopupMenuItem<_TagAction>(
              value: _TagAction.delete,
              child: Text('Delete'),
            ),
          ];
        },
      ),
    );
  }
}

class _RenameTagDialog extends StatefulWidget {
  const _RenameTagDialog({required this.initial});

  final String initial;

  @override
  State<_RenameTagDialog> createState() => _RenameTagDialogState();
}

class _RenameTagDialogState extends State<_RenameTagDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String? error = TagName.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename tag'),
      content: TextField(
        key: const Key('rename-tag-field'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (String _) => _submit(),
        onChanged: (String _) {
          if (_error != null) {
            setState(() => _error = TagName.validate(_controller.text));
          }
        },
        decoration: InputDecoration(
          labelText: 'Name',
          errorText: _error,
          helperText: 'Using the name of another tag merges the two.',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('confirm-rename-tag'),
          onPressed: _submit,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
