import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A real empty state, not a blank list. Shown when the user has no decks.
class EmptyDecks extends StatelessWidget {
  const EmptyDecks({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          CustomPaint(
            size: const Size(160, 160),
            painter: _EmptyDecksPainter(
              ink: scheme.primary,
              paper: scheme.surfaceContainerLowest,
              accent: scheme.secondary,
              hairline: scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'No decks yet',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            'A deck is a small stack of cards you want to remember. Start with one subject.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add a deck'),
          ),
        ],
      ),
    );
  }
}

class _EmptyDecksPainter extends CustomPainter {
  const _EmptyDecksPainter({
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
    final Offset center = size.center(Offset.zero);
    final Paint fill = Paint()..color = paper;
    final Paint stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint accentFill = Paint()..color = accent;
    final Paint dash = Paint()
      ..color = hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawCircle(center, size.width * 0.46, fill);
    final Path ring = Path()
      ..addOval(Rect.fromCircle(center: center, radius: size.width * 0.42));
    for (final ui.PathMetric metric in ring.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final double end = math.min(distance + 6, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), dash);
        distance += 11;
      }
    }

    _card(
      canvas,
      center.translate(10, 14),
      size,
      fill,
      stroke,
      0.46,
      0.34,
    );
    _card(
      canvas,
      center.translate(-6, -2),
      size,
      fill,
      stroke,
      0.5,
      0.36,
    );
    canvas.drawCircle(center.translate(28, -36), 7, accentFill);
  }

  void _card(
    Canvas canvas,
    Offset center,
    Size size,
    Paint fill,
    Paint stroke,
    double widthFactor,
    double heightFactor,
  ) {
    final RRect rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: size.width * widthFactor,
        height: size.height * heightFactor,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(rect, fill);
    canvas.drawRRect(rect, stroke);
  }

  @override
  bool shouldRepaint(covariant _EmptyDecksPainter oldDelegate) {
    return oldDelegate.ink != ink ||
        oldDelegate.paper != paper ||
        oldDelegate.accent != accent ||
        oldDelegate.hairline != hairline;
  }
}
