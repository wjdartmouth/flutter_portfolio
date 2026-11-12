import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/motion.dart';

/// A compact circular progress mark used on the Today header.
class TodayRing extends StatelessWidget {
  const TodayRing({
    super.key,
    required this.completed,
    required this.total,
    this.size = 64,
    this.celebrate = false,
  });

  final int completed;
  final int total;
  final double size;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double progress = total == 0 ? 0 : (completed / total).clamp(0, 1);
    final String label = total == 0
        ? 'No habits yet'
        : '$completed of $total complete today';
    final Duration duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 640),
    );

    return Semantics(
      label: label,
      value: '${(progress * 100).round()} percent',
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double animated, Widget? child) {
          return SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: <Widget>[
                if (celebrate && !AppMotion.reduce(context))
                  _CompletionHalo(size: size, color: scheme.primary),
                CustomPaint(
                  size: Size.square(size),
                  painter: _RingPainter(
                    progress: animated,
                    track: scheme.surfaceContainerHigh,
                    fill: scheme.primary,
                  ),
                ),
                child!,
              ],
            ),
          );
        },
        child: ExcludeSemantics(
          child: AnimatedSwitcher(
            duration: AppMotion.duration(
              context,
              const Duration(milliseconds: 280),
            ),
            child: Text(
              total == 0 ? '–' : '$completed',
              key: ValueKey<int>(completed),
              style: text.titleLarge?.copyWith(
                fontSize: size * 0.32,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletionHalo extends StatefulWidget {
  const _CompletionHalo({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  State<_CompletionHalo> createState() => _CompletionHaloState();
}

class _CompletionHaloState extends State<_CompletionHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _HaloPainter(
              progress: _controller.value,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  const _HaloPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) {
      return;
    }
    final Offset center = size.center(Offset.zero);
    final double fade = progress < 0.35 ? 1 : (1 - ((progress - 0.35) / 0.65));
    final double radius =
        (size.width / 2) + (14 * Curves.easeOutCubic.transform(progress));
    final Paint paint = Paint()
      ..color = color.withValues(alpha: 0.35 * fade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * (1 - progress * 0.5);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _HaloPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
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
