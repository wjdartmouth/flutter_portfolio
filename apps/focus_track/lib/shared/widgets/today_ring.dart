import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A compact circular progress mark used on the Today header.
class TodayRing extends StatelessWidget {
  const TodayRing({
    super.key,
    required this.completed,
    required this.total,
    this.size = 64,
  });

  final int completed;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double progress = total == 0 ? 0 : (completed / total).clamp(0, 1);
    final String label = total == 0
        ? 'No habits yet'
        : '$completed of $total complete today';

    return Semantics(
      label: label,
      value: '${(progress * 100).round()} percent',
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            CustomPaint(
              size: Size.square(size),
              painter: _RingPainter(
                progress: progress,
                track: scheme.surfaceContainerHigh,
                fill: scheme.primary,
              ),
            ),
            Text(
              total == 0 ? '–' : '$completed',
              style: text.titleLarge?.copyWith(
                fontSize: size * 0.32,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.fill,
  });

  final double progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double stroke = size.width * 0.1;
    final double radius = (size.width - stroke) / 2;
    final Paint trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final Paint fillPaint = Paint()
      ..color = fill
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress <= 0) {
      return;
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.track != track ||
        oldDelegate.fill != fill;
  }
}
