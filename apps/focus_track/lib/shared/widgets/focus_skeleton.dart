import 'package:flutter/material.dart';

import '../utils/motion.dart';

const Key todayListSkeletonKey = Key('today-list-skeleton');
const Key habitDetailSkeletonKey = Key('habit-detail-skeleton');
const Key weeklyProgressSkeletonKey = Key('weekly-progress-skeleton');

/// A rounded placeholder used while habit data is loading.
class FocusSkeletonBar extends StatelessWidget {
  const FocusSkeletonBar({
    super.key,
    this.width,
    this.height = 16,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FocusSkeleton(
      width: width,
      height: height,
      borderRadius: BorderRadius.circular(radius),
    );
  }
}

class FocusSkeletonCircle extends StatelessWidget {
  const FocusSkeletonCircle({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return FocusSkeleton(
      width: size,
      height: size,
      borderRadius: BorderRadius.circular(size / 2),
    );
  }
}

/// Paper-and-ink placeholder with a soft shimmer. Shimmer is skipped when
/// the system Reduce Motion setting is on.
class FocusSkeleton extends StatelessWidget {
  const FocusSkeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  final double? width;
  final double height;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget box = SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: borderRadius,
        ),
      ),
    );
    if (AppMotion.reduce(context)) {
      return box;
    }
    return _Shimmer(
      base: scheme.surfaceContainerHigh,
      highlight: scheme.surfaceContainerLowest,
      child: box,
    );
  }
}

class TodayListSkeleton extends StatelessWidget {
  const TodayListSkeleton({super.key = todayListSkeletonKey});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading habits',
      child: const Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FocusSkeletonBar(width: 92, height: 14),
                      SizedBox(height: 16),
                      FocusSkeletonBar(width: 200, height: 36, radius: 10),
                      SizedBox(height: 10),
                      FocusSkeletonBar(width: 140, height: 20, radius: 8),
                      SizedBox(height: 12),
                      FocusSkeletonBar(width: 180, height: 16),
                    ],
                  ),
                ),
                SizedBox(width: 12),
                FocusSkeletonCircle(size: 88),
              ],
            ),
            SizedBox(height: 24),
            FocusSkeletonBar(height: 76, radius: 20),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 76, radius: 20),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 76, radius: 20),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 76, radius: 20),
          ],
        ),
      ),
    );
  }
}

class HabitDetailSkeleton extends StatelessWidget {
  const HabitDetailSkeleton({super.key = habitDetailSkeletonKey});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading habit',
      child: const Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                FocusSkeletonBar(width: 64, height: 64, radius: 18),
                SizedBox(width: 16),
                FocusSkeletonBar(width: 180, height: 28, radius: 8),
              ],
            ),
            SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(child: FocusSkeletonBar(height: 88, radius: 20)),
                SizedBox(width: 12),
                Expanded(child: FocusSkeletonBar(height: 88, radius: 20)),
              ],
            ),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 72, radius: 20),
            SizedBox(height: 28),
            FocusSkeletonBar(width: 140, height: 22, radius: 8),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 180, radius: 20),
          ],
        ),
      ),
    );
  }
}

class WeeklyProgressSkeleton extends StatelessWidget {
  const WeeklyProgressSkeleton({super.key = weeklyProgressSkeletonKey});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading weekly progress',
      child: const Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FocusSkeletonBar(width: 88, height: 14),
            SizedBox(height: 12),
            FocusSkeletonBar(width: 200, height: 28, radius: 8),
            SizedBox(height: 12),
            FocusSkeletonBar(width: 220, height: 16),
            SizedBox(height: 24),
            FocusSkeletonBar(height: 200, radius: 20),
            SizedBox(height: 28),
            FocusSkeletonBar(width: 100, height: 22, radius: 8),
            SizedBox(height: 12),
            FocusSkeletonBar(height: 72, radius: 16),
            SizedBox(height: 10),
            FocusSkeletonBar(height: 72, radius: 16),
          ],
        ),
      ),
    );
  }
}

class _Shimmer extends StatefulWidget {
  const _Shimmer({
    required this.base,
    required this.highlight,
    required this.child,
  });

  final Color base;
  final Color highlight;
  final Widget child;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (Rect bounds) {
            final double t = _controller.value;
            return LinearGradient(
              begin: Alignment(-1 + (t * 2), 0),
              end: Alignment(t * 2, 0),
              colors: <Color>[widget.base, widget.highlight, widget.base],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
