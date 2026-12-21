import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/status_views.dart';
import '../domain/note.dart';
import '../domain/note_sort.dart';
import 'journal_providers.dart';
import 'widgets/note_card.dart';
import 'widgets/note_deleted_snackbar.dart';
import 'widgets/swipe_to_delete.dart';

class NoteListScreen extends ConsumerWidget {
  const NoteListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Note>> notes = ref.watch(notesProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: notes.when(
          skipLoadingOnReload: true,
          loading: () => const LoadingView(label: 'Opening your journal'),
          error: (Object error, StackTrace stackTrace) {
            return ErrorView(
              message: 'Could not open your journal.',
              onRetry: () => ref.invalidate(notesProvider),
            );
          },
          data: (List<Note> items) => _NoteList(notes: items),
        ),
      ),
    );
  }
}

class _NoteList extends ConsumerStatefulWidget {
  const _NoteList({required this.notes});

  final List<Note> notes;

  @override
  ConsumerState<_NoteList> createState() => _NoteListState();
}

class _NoteListState extends ConsumerState<_NoteList> {
  /// Notes swiped away whose delete has not reached the stream yet.
  final Set<String> _hidden = <String>{};

  Future<void> _delete(Note note) async {
    final JournalActions actions = ref.read(journalActionsProvider);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _hidden.add(note.id));
    try {
      await actions.deleteNote(note.id);
      showNoteDeletedSnackBar(messenger, actions: actions, noteId: note.id);
    } catch (error) {
      if (mounted) {
        setState(() => _hidden.remove(note.id));
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Could not delete the note.')),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final NoteSort sort = ref
        .watch(noteSortProvider)
        .maybeWhen(
          data: (NoteSort value) => value,
          orElse: () => NoteSort.updated,
        );
    final List<Note> visible = <Note>[
      for (final Note note in widget.notes)
        if (!_hidden.contains(note.id)) note,
    ];
    // Forget hidden ids once the stream no longer reports them, so an undo
    // brings the note back.
    final Set<String> present = widget.notes.map((Note n) => n.id).toSet();
    _hidden.removeWhere((String id) => !present.contains(id));

    final int count = visible.length;
    final String summary = widget.notes.isEmpty
        ? 'Start with one thing you learned today.'
        : count == 1
        ? '1 note on this device.'
        : '$count notes on this device.';

    return Scaffold(
      floatingActionButton: widget.notes.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('new-note'),
              onPressed: () => context.push('/notes/new'),
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('New note'),
            ),
      body: CustomScrollView(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'FieldNotes',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                            fontFamily: 'Fraunces',
                            fontStyle: FontStyle.italic,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Journal', style: theme.textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        Text(
                          summary,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.notes.isNotEmpty)
                    PopupMenuButton<NoteSort>(
                      key: const Key('sort-notes'),
                      tooltip: 'Sort notes',
                      icon: const Icon(Icons.sort_rounded),
                      initialValue: sort,
                      onSelected: (NoteSort value) {
                        ref.read(noteSortProvider.notifier).setSort(value);
                      },
                      itemBuilder: (BuildContext context) {
                        return <PopupMenuEntry<NoteSort>>[
                          for (final NoteSort option in NoteSort.values)
                            PopupMenuItem<NoteSort>(
                              value: option,
                              child: Text(
                                option == sort
                                    ? '${option.label}  ✓'
                                    : option.label,
                              ),
                            ),
                        ];
                      },
                    ),
                ],
              ),
            ),
          ),
          if (widget.notes.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyJournal(onAdd: () => context.push('/notes/new')),
            )
          else if (visible.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: LoadingView(label: 'Updating'),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              sliver: SliverList.separated(
                itemCount: visible.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  final Note note = visible[index];
                  return SwipeToDelete(
                    itemKey: ValueKey<String>('dismiss-note-${note.id}'),
                    onDismissed: () => _delete(note),
                    child: NoteCard(
                      note: note,
                      onOpen: () => context.push('/notes/${note.id}'),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Empty journal: a drawn notebook page with a ruled margin.
class EmptyJournal extends StatelessWidget {
  const EmptyJournal({super.key, required this.onAdd, this.title, this.body});

  final VoidCallback? onAdd;
  final String? title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CustomPaint(
              size: const Size(120, 120),
              painter: _NotebookPainter(
                ink: scheme.primary,
                paper: scheme.surfaceContainerLowest,
                accent: scheme.secondary,
                hairline: scheme.outlineVariant,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title ?? 'Your journal is empty',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              body ?? 'Write down what you learned, add a tag, and find it again with search.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (onAdd != null) ...<Widget>[
              const SizedBox(height: 28),
              FilledButton.icon(
                key: const Key('empty-new-note'),
                onPressed: onAdd,
                icon: const Icon(Icons.edit_note_rounded),
                label: const Text('Write a note'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotebookPainter extends CustomPainter {
  const _NotebookPainter({
    required this.ink,
    required this.paper,
    required this.accent,
    required this.hairline,
  });

  final Color ink;
  final Color paper;
  final Color accent;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect page = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.2,
        size.height * 0.08,
        size.width * 0.6,
        size.height * 0.84,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(page, Paint()..color = paper);
    canvas.drawRRect(
      page,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final double marginX = size.width * 0.32;
    canvas.drawLine(
      Offset(marginX, size.height * 0.08),
      Offset(marginX, size.height * 0.92),
      Paint()
        ..color = accent
        ..strokeWidth = 1.6,
    );
    final Paint rule = Paint()
      ..color = hairline
      ..strokeWidth = 1.4;
    for (var i = 0; i < 5; i++) {
      final double y = size.height * (0.24 + i * 0.13);
      canvas.drawLine(
        Offset(marginX + 6, y),
        Offset(size.width * 0.72, y),
        rule,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NotebookPainter oldDelegate) {
    return oldDelegate.ink != ink ||
        oldDelegate.paper != paper ||
        oldDelegate.accent != accent ||
        oldDelegate.hairline != hairline;
  }
}
