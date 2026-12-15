import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated progress ring used for calories, water and macro energy.
///
/// The arc starts at the top and grows clockwise, matching how a day fills up.
/// When the value passes 1 the ring closes and a soft outer halo appears, so
/// overshooting the goal reads as an event rather than a silent clamp.
class NutritionRing extends StatelessWidget {
  const NutritionRing({
    super.key,
    required this.value,
    this.size = 168,
    this.strokeWidth = 14,
    this.colors = const <Color>[Color(0xFF6FE3C8), Color(0xFFFFFFFF)],
    this.trackColor,
    this.child,
    this.semanticLabel,
    this.gap = 0.22,
  });

  /// 0..1 (values above 1 are clamped, the caller shows the overshoot).
  final double value;
  final double size;
  final double strokeWidth;
  final List<Color> colors;
  final Color? trackColor;
  final Widget? child;
  final String? semanticLabel;

  /// Empty slice at the bottom of the track, in radians. A small breathing gap
  /// keeps the ring from reading as a plain donut.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double progress, Widget? _) {
            return CustomPaint(
              painter: _RingPainter(
                progress: progress,
                strokeWidth: strokeWidth,
                colors: colors,
                trackColor: trackColor ?? scheme.outlineVariant,
                gap: gap,
              ),
              child: Center(child: child),
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.colors,
    required this.trackColor,
    required this.gap,
  });

  final double progress;
  final double strokeWidth;
  final List<Color> colors;
  final Color trackColor;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Start at the bottom gap so the opening sits under the thumb naturally.
    final startAngle = math.pi / 2 + gap / 2;
    final totalSweep = 2 * math.pi - gap;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, startAngle, totalSweep, false, track);

    if (progress <= 0) return;

    final sweep = totalSweep * progress;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: colors.length == 1
            ? <Color>[colors.first, colors.first]
            : colors,
        transform: GradientRotation(startAngle - math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, startAngle, sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.gap != gap;
}
