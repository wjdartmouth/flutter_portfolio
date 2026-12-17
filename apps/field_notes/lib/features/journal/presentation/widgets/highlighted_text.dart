import 'package:material_ui/material_ui.dart';

import '../../domain/search_hit.dart';

/// Text with the matched search words marked in ochre.
class HighlightedText extends StatelessWidget {
  const HighlightedText({
    super.key,
    required this.segments,
    this.style,
    this.maxLines,
  });

  final List<TextSegment> segments;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle base = style ?? DefaultTextStyle.of(context).style;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          for (final TextSegment segment in segments)
            TextSpan(
              text: segment.text,
              style: segment.highlighted
                  ? base.copyWith(
                      backgroundColor: scheme.secondaryContainer,
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    )
                  : null,
            ),
        ],
      ),
      style: base,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
    );
  }
}
