import 'package:material_ui/material_ui.dart';

import '../../domain/note.dart';

/// Small squared labels for the tags on a note, like tabs on a notebook page.
class TagChips extends StatelessWidget {
  const TagChips({super.key, required this.tags, this.maxVisible = 3});

  final List<Tag> tags;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final List<Tag> visible = tags.take(maxVisible).toList();
    final int hidden = tags.length - visible.length;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        for (final Tag tag in visible)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tag.name,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        if (hidden > 0)
          Text(
            '+$hidden',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}
