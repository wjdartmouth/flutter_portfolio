import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../shared/utils/note_dates.dart';
import '../../domain/note.dart';
import 'tag_chips.dart';

/// One journal entry in a list: a ruled left edge in the accent color, the
/// title in Fraunces, a one-line preview, tags, and the last edit date.
class NoteCard extends ConsumerWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onOpen,
    this.title,
    this.snippet,
  });

  final Note note;
  final VoidCallback onOpen;

  /// Optional replacement title and body, used by search results to show
  /// highlighted matches.
  final Widget? title;
  final Widget? snippet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final DateTime now = ref.watch(clockProvider)();
    final String preview = note.preview;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('note-${note.id}'),
        onTap: onOpen,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                width: 4,
                color: note.pinned ? scheme.secondary : scheme.primary,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child:
                                title ??
                                Text(
                                  note.title,
                                  style: theme.textTheme.titleLarge,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                          ),
                          if (note.pinned) ...<Widget>[
                            const SizedBox(width: 8),
                            Icon(
                              Icons.push_pin_rounded,
                              size: 18,
                              color: scheme.secondary,
                              semanticLabel: 'Pinned',
                            ),
                          ],
                        ],
                      ),
                      if (snippet != null) ...<Widget>[
                        const SizedBox(height: 6),
                        snippet!,
                      ] else if (preview.isNotEmpty) ...<Widget>[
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
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(child: TagChips(tags: note.tags)),
                          const SizedBox(width: 8),
                          Text(
                            NoteDates.label(note.updatedAt, now),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
