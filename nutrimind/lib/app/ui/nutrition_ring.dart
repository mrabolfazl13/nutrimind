import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animated progress ring used for calories, water and macro energy.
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
  });

  /// 0..1 (values above 1 are clamped, the caller shows the overshoot).
  final double value;
  final double size;
  final double strokeWidth;
  final List<Color> colors;
  final Color? trackColor;
  final Widget? child;
  final String? semanticLabel;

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
          duration: const Duration(milliseconds: 850),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double progress, Widget? _) {
            return CustomPaint(
              painter: _RingPainter(
                progress: progress,
                strokeWidth: strokeWidth,
                colors: colors,
                trackColor: trackColor ?? scheme.outlineVariant,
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
  });

  final double progress;
  final double strokeWidth;
  final List<Color> colors;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    if (progress <= 0) return;
    const startAngle = -math.pi / 2;
    final sweep = 2 * math.pi * progress;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: startAngle,
        endAngle: startAngle + 2 * math.pi,
        colors: colors.length == 1 ? <Color>[colors.first, colors.first] : colors,
      ).createShader(rect);
    canvas.drawArc(rect, startAngle, sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
