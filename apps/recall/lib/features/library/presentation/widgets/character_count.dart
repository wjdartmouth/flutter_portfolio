import 'package:material_ui/material_ui.dart';

/// Used and remaining characters against a domain max length.
///
/// Presentation only. Field errors still come from validation.dart.
class CharacterCount extends StatelessWidget {
  const CharacterCount({
    super.key,
    required this.used,
    required this.maxLength,
  });

  final int used;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int remaining = maxLength - used;
    final String remainingLabel = remaining >= 0
        ? '$remaining left'
        : '${-remaining} over';
    return Text(
      '$used / $maxLength · $remainingLabel',
      style: theme.textTheme.labelMedium?.copyWith(
        color: remaining >= 0
            ? theme.colorScheme.onSurfaceVariant
            : theme.colorScheme.error,
      ),
    );
  }
}
