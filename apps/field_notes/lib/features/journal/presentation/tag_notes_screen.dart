import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import 'journal_providers.dart';
import 'note_list_screen.dart';
import 'widgets/note_card.dart';
import 'widgets/note_deleted_snackbar.dart';
import 'widgets/swipe_to_delete.dart';

/// Notes filtered by one tag, at `/tags/:tagId`.
class TagNotesScreen extends ConsumerWidget {
  const TagNotesScreen({super.key, required this.tagId});

  final String tagId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Tag?> tag = ref.watch(tagProvider(tagId));
    final AsyncValue<List<Note>> notes = ref.watch(tagNotesProvider(tagId));
    final String title = tag.asData?.value?.name ?? 'Tag';

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go('/tags')),
        title: Text(title),
      ),
      floatingActionButton: tag.asData?.value == null
          ? null
          : FloatingActionButton.extended(
              key: const Key('new-note-in-tag'),
              onPressed: () => context.push('/notes/new?tag=$tagId'),
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('New note'),
            ),
      body: tag.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(label: 'Loading tag'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          message: 'Could not load this tag.',
          onRetry: () => ref.invalidate(tagProvider(tagId)),
        ),
        data: (Tag? value) {
          if (value == null) {
            return MessageView(
              title: 'Tag not found',
              body: 'This tag was deleted or does not exist on this device.',
              actionLabel: 'Back to tags',
              onAction: () => context.go('/tags'),
            );
          }
          return notes.when(
            skipLoadingOnReload: true,
            loading: () => const LoadingView(label: 'Loading notes'),
            error: (Object error, StackTrace stackTrace) => ErrorView(
              message: 'Could not load notes for this tag.',
              onRetry: () => ref.invalidate(tagNotesProvider(tagId)),
            ),
            data: (List<Note> items) {
              if (items.isEmpty) {
                return EmptyJournal(
                  title: 'No notes with "${value.name}"',
                  body: 'Add this tag to a note, or write a new one here.',
                  onAdd: () => context.push('/notes/new?tag=$tagId'),
                );
              }
              final String count = items.length == 1
                  ? '1 note'
                  : '${items.length} notes';
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
                itemCount: items.length + 1,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return Text(count, style: theme.textTheme.labelMedium);
                  }
                  final Note note = items[index - 1];
                  return SwipeToDelete(
                    itemKey: ValueKey<String>('dismiss-tag-note-${note.id}'),
                    onDismissed: () async {
                      final JournalActions actions = ref.read(
                        journalActionsProvider,
                      );
                      final ScaffoldMessengerState messenger =
                          ScaffoldMessenger.of(context);
                      await actions.deleteNote(note.id);
                      showNoteDeletedSnackBar(
                        messenger,
                        actions: actions,
                        noteId: note.id,
                      );
                    },
                    child: NoteCard(
                      note: note,
                      onOpen: () => context.push('/notes/${note.id}'),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
