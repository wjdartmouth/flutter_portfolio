import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/utils/motion.dart';

/// A 48dp check-off control with a fill, a drawn check mark, and a short spark burst.
class CompletionToggle extends StatefulWidget {
  const CompletionToggle({
    super.key,
    required this.completed,
    required this.color,
    required this.semanticLabel,
    required this.onChanged,
  });

  final bool completed;
  final Color color;
  final String semanticLabel;
  final ValueChanged<bool> onChanged;

  @override
  State<CompletionToggle> createState() => _CompletionToggleState();
}

class _CompletionToggleState extends State<CompletionToggle>
    with TickerProviderStateMixin {
  late final AnimationController _fill;
  late final AnimationController _burst;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    if (widget.completed) {
      _fill.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduce = AppMotion.reduce(context);
    _fill.duration = reduce ? Duration.zero : const Duration(milliseconds: 420);
    _fill.reverseDuration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 220);
    _burst.duration = reduce
        ? Duration.zero
        : const Duration(milliseconds: 560);
  }

  @override
  void didUpdateWidget(covariant CompletionToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.completed == widget.completed) {
      return;
    }
    final bool reduce = AppMotion.reduce(context);
    if (widget.completed) {
      if (reduce) {
        _fill.value = 1;
        _burst.value = 0;
      } else {
        _fill.forward();
        _burst.forward(from: 0);
      }
    } else if (reduce) {
      _fill.value = 0;
    } else {
      _fill.reverse();
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (!AppMotion.reduce(context)) {
      HapticFeedback.lightImpact();
    }
    widget.onChanged(!widget.completed);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      checked: widget.completed,
      label: widget.semanticLabel,
      child: InkWell(
        onTap: _handleTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 48,
          height: 48,
          child: AnimatedBuilder(
            animation: Listenable.merge(<Listenable>[_fill, _burst]),
            builder: (BuildContext context, Widget? child) {
              final double fill = Curves.easeOutCubic.transform(_fill.value);
              final double scale = 1 + (math.sin(fill * math.pi) * 0.12);
              return Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  CustomPaint(
                    size: const Size(48, 48),
                    painter: _BurstPainter(
                      progress: _burst.value,
                      color: widget.color,
                    ),
                  ),
                  Transform.scale(
                    scale: scale,
                    child: CustomPaint(
                      size: const Size(30, 30),
                      painter: _TogglePainter(
                        progress: fill,
                        color: widget.color,
                        outline: scheme.outline,
                        check: scheme.surface,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TogglePainter extends CustomPainter {
  const _TogglePainter({
    required this.progress,
    required this.color,
    required this.outline,
    required this.check,
  });

  final double progress;
  final Color color;
  final Color outline;
  final Color check;

  static Path _checkPath(Size size) {
    return Path()
      ..moveTo(size.width * 0.26, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.70)
      ..lineTo(size.width * 0.76, size.height * 0.32);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;
    final Paint ring = Paint()
      ..color = Color.lerp(outline, color, progress)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final Paint fill = Paint()
      ..color = color.withValues(alpha: progress)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius - 1, ring);
    if (progress > 0) {
      canvas.drawCircle(center, (radius - 1) * (0.85 + 0.15 * progress), fill);
    }

    if (progress <= 0) {
      return;
    }
    final Paint checkPaint = Paint()
      ..color = check
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Draw the check as a growing stroke so the motion is readable.
    final double checkProgress = ((progress - 0.35) / 0.65).clamp(0.0, 1.0);
    if (checkProgress <= 0) {
      return;
    }
    for (final PathMetric metric in _checkPath(size).computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * checkProgress),
        checkPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TogglePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.outline != outline ||
        oldDelegate.check != check;
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) {
      return;
    }
    final Offset center = size.center(Offset.zero);
    final double fade = progress < 0.4 ? 1 : (1 - ((progress - 0.4) / 0.6));
    final double travel = Curves.easeOutCubic.transform(progress) * 16;
    final Paint paint = Paint()..color = color.withValues(alpha: fade);

    for (var i = 0; i < 5; i++) {
      final double angle = -math.pi / 2 + (i * (2 * math.pi / 5));
      final Offset offset =
          Offset(math.cos(angle), math.sin(angle)) * (10 + travel);
      canvas.drawCircle(center + offset, 2.2 * (1 - progress * 0.4), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
