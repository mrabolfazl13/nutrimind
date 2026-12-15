import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/formatting.dart';
import '../../../app/preferences.dart';
import '../../../core/nutrition/weight_trend.dart';

/// Weight chart with a moving-average line and raw weigh-in dots.
///
/// Single measurements fluctuate; the smoothed line is the signal, so the raw
/// dots are deliberately quiet (small, hollow) while the average is drawn
/// heavier.
class WeightChart extends StatelessWidget {
  const WeightChart({
    super.key,
    required this.trend,
    required this.preferences,
    this.height = 190,
  });

  final WeightTrend trend;
  final Preferences preferences;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.nutritionColors;
    final scheme = Theme.of(context).colorScheme;
    if (trend.series.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Text(
              trend.note,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (BuildContext context, double progress, Widget? _) {
          return CustomPaint(
            painter: _WeightChartPainter(
              trend: trend,
              progress: progress,
              lineColor: scheme.primary,
              averageColor: colors.protein,
              gridColor: scheme.outlineVariant.withValues(alpha: 0.5),
              textColor: scheme.onSurface.withValues(alpha: 0.5),
              dotFill: scheme.surface,
              format: preferences,
            ),
          );
        },
      ),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter({
    required this.trend,
    required this.progress,
    required this.lineColor,
    required this.averageColor,
    required this.gridColor,
    required this.textColor,
    required this.dotFill,
    required this.format,
  });

  final WeightTrend trend;
  final double progress;
  final Color lineColor;
  final Color averageColor;
  final Color gridColor;
  final Color textColor;
  final Color dotFill;
  final Preferences format;

  static const double _leftPad = 40;
  static const double _bottomPad = 22;
  static const double _topPad = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final series = trend.series;
    if (series.isEmpty) return;
    final weights = <double>[
      ...series.map((WeightTrendPoint p) => p.weightKg),
      ...series.map((WeightTrendPoint p) => p.movingAverageKg),
    ];
    var minW = weights.reduce(math.min);
    var maxW = weights.reduce(math.max);
    if ((maxW - minW).abs() < 0.8) {
      minW -= 0.4;
      maxW += 0.4;
    }
    final range = maxW - minW;
    minW -= range * 0.15;
    maxW += range * 0.15;

    final chartWidth = size.width - _leftPad;
    final chartHeight = size.height - _topPad - _bottomPad;

    double dx(int index) => _leftPad +
        (series.length == 1
            ? chartWidth / 2
            : chartWidth * index / (series.length - 1));
    double dy(double weight) =>
        _topPad + chartHeight - ((weight - minW) / (maxW - minW)) * chartHeight;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = _topPad + chartHeight * i / 3;
      canvas.drawLine(
        Offset(_leftPad, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    final textPainter = TextPainter(textDirection: TextDirection.rtl);
    void drawLabel(String text, Offset offset) {
      textPainter
        ..text = TextSpan(
          text: text,
          style: TextStyle(
            color: textColor,
            fontSize: 10,
            fontFamily: 'Vazirmatn',
          ),
        )
        ..layout();
      textPainter.paint(canvas, offset);
    }

    drawLabel(format.number(maxW, decimals: 1), const Offset(0, 10));
    drawLabel(
      format.number(minW, decimals: 1),
      Offset(0, size.height - _bottomPad - 6),
    );

    final actualPath = Path();
    final areaPath = Path();
    for (var i = 0; i < series.length; i++) {
      final point = Offset(dx(i), dy(series[i].weightKg));
      if (i == 0) {
        actualPath.moveTo(point.dx, point.dy);
        areaPath.moveTo(point.dx, size.height - _bottomPad);
        areaPath.lineTo(point.dx, point.dy);
      } else {
        actualPath.lineTo(point.dx, point.dy);
        areaPath.lineTo(point.dx, point.dy);
      }
    }
    areaPath.lineTo(dx(series.length - 1), size.height - _bottomPad);
    areaPath.close();

    final areaPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, _topPad),
        Offset(0, size.height - _bottomPad),
        <Color>[
          lineColor.withValues(alpha: 0.20),
          lineColor.withValues(alpha: 0.00),
        ],
      );
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width, size.height - _bottomPad + 1),
    );
    canvas.drawPath(areaPath, areaPaint);
    canvas.restore();

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, _leftPad + chartWidth * progress, size.height),
    );

    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(actualPath, linePaint);

    final avgPath = Path();
    for (var i = 0; i < series.length; i++) {
      final point = Offset(dx(i), dy(series[i].movingAverageKg));
      if (i == 0) {
        avgPath.moveTo(point.dx, point.dy);
      } else {
        avgPath.lineTo(point.dx, point.dy);
      }
    }
    final avgPaint = Paint()
      ..color = averageColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(avgPath, avgPaint);

    // Hollow dots: the average line carries the message, the raw weigh-ins
    // only need to be locatable.
    final dotRing = Paint()
      ..color = lineColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final dotCore = Paint()..color = dotFill;
    for (var i = 0; i < series.length; i++) {
      final point = Offset(dx(i), dy(series[i].weightKg));
      canvas.drawCircle(point, 3, dotCore);
      canvas.drawCircle(point, 3, dotRing);
    }
    canvas.restore();

    if (series.length > 1) {
      drawLabel(
        format.jalaliShort(series.first.day),
        Offset(size.width - 52, size.height - 14),
      );
      drawLabel(
        format.jalaliShort(series.last.day),
        Offset(_leftPad + 2, size.height - 14),
      );
    }
  }

  @override
  bool shouldRepaint(_WeightChartPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trend != trend ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.averageColor != averageColor ||
      oldDelegate.dotFill != dotFill;
}
