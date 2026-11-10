import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

/// A real empty state, not a blank list. Shown when the user has no habits.
class EmptyHabits extends StatelessWidget {
  const EmptyHabits({super.key, required this.onAdd});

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
            painter: EmptyHabitsMarkPainter(
              ink: scheme.primary,
              paper: scheme.surfaceContainerLowest,
              gold: scheme.secondary,
              hairline: scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'No habits yet',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            'Start with one small practice you can repeat tomorrow. A short reading session is enough.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add a habit'),
          ),
        ],
      ),
    );
  }
}

class EmptyHabitsMarkPainter extends CustomPainter {
  const EmptyHabitsMarkPainter({
    required this.ink,
    required this.paper,
    required this.gold,
    required this.hairline,
  });

  final Color ink;
  final Color paper;
  final Color gold;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final Paint fill = Paint()..color = paper;
    final Paint inkStroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint goldFill = Paint()..color = gold;
    final Paint dash = Paint()
      ..color = hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    canvas.drawCircle(center, size.width * 0.46, fill);

    final Path dashed = Path()
      ..addOval(Rect.fromCircle(center: center, radius: size.width * 0.42));
    _drawDashed(canvas, dashed, dash, 6, 5);

    final RRect page = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center.translate(0, 4),
        width: size.width * 0.42,
        height: size.height * 0.46,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(page, fill);
    canvas.drawRRect(page, inkStroke);

    final double left = page.left + 16;
    final double right = page.right - 16;
    for (var i = 0; i < 4; i++) {
      final double y = page.top + 22 + (i * 14);
      canvas.drawLine(Offset(left, y), Offset(right - (i == 3 ? 18 : 0), y), inkStroke);
    }

    canvas.drawCircle(Offset(page.right - 8, page.top + 10), 6, goldFill);
  }

  void _drawDashed(
    Canvas canvas,
    Path path,
    Paint paint,
    double dash,
    double gap,
  ) {
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final double end = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant EmptyHabitsMarkPainter oldDelegate) {
    return oldDelegate.ink != ink ||
        oldDelegate.paper != paper ||
        oldDelegate.gold != gold ||
        oldDelegate.hairline != hairline;
  }
}
