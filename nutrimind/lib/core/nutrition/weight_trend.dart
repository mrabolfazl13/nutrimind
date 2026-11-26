import 'dart:math' as math;

class WeightPoint {
  const WeightPoint({required this.day, required this.weightKg});

  final DateTime day;
  final double weightKg;
}

class WeightTrendPoint {
  const WeightTrendPoint({
    required this.day,
    required this.weightKg,
    required this.movingAverageKg,
  });

  final DateTime day;
  final double weightKg;
  final double movingAverageKg;
}

/// Summary of the recorded weight development.
///
/// The analyzer deliberately reports a *trend*, not a verdict: short-term
/// water fluctuation is normal and single days are never interpreted alone.
class WeightTrend {
  const WeightTrend({
    required this.series,
    required this.lastWeightKg,
    required this.lastMovingAverageKg,
    required this.weeklyRateKg,
    required this.totalChangeKg,
    required this.spanDays,
    required this.sufficientData,
    required this.note,
  });

  final List<WeightTrendPoint> series;
  final double? lastWeightKg;
  final double? lastMovingAverageKg;
  final double? weeklyRateKg;
  final double? totalChangeKg;
  final int spanDays;
  final bool sufficientData;
  final String note;

  static const WeightTrend empty = WeightTrend(
    series: <WeightTrendPoint>[],
    lastWeightKg: null,
    lastMovingAverageKg: null,
    weeklyRateKg: null,
    totalChangeKg: null,
    spanDays: 0,
    sufficientData: false,
    note: 'هنوز وزنی ثبت نشده است.',
  );
}

class WeightTrendAnalyzer {
  const WeightTrendAnalyzer({this.windowDays = 7});

  final int windowDays;

  WeightTrend analyze(List<WeightPoint> raw) {
    final valid = raw
        .where((WeightPoint p) => p.weightKg > 0 && !p.weightKg.isNaN)
        .toList();
    if (valid.isEmpty) return WeightTrend.empty;

    valid.sort((WeightPoint a, WeightPoint b) => a.day.compareTo(b.day));

    // One entry per calendar day (the last record wins).
    final byDay = <DateTime, double>{};
    for (final point in valid) {
      final day = DateTime(point.day.year, point.day.month, point.day.day);
      byDay[day] = point.weightKg;
    }
    final days = byDay.keys.toList()..sort();

    final series = <WeightTrendPoint>[];
    for (var i = 0; i < days.length; i++) {
      final start = math.max(0, i - windowDays + 1);
      final window = days.sublist(start, i + 1);
      final values = window.map((DateTime d) => byDay[d]!).toList();
      final average = values.reduce((double a, double b) => a + b) / values.length;
      series.add(WeightTrendPoint(
        day: days[i],
        weightKg: byDay[days[i]]!,
        movingAverageKg: average,
      ));
    }

    final spanDays = days.last.difference(days.first).inDays;
    final sufficient = days.length >= 4 && spanDays >= 10;

    final slopePerWeek = _weeklySlope(series);
    final last = series.last;
    final totalChange = days.length < 2
        ? null
        : byDay[days.last]! - byDay[days.first]!;

    return WeightTrend(
      series: List<WeightTrendPoint>.unmodifiable(series),
      lastWeightKg: last.weightKg,
      lastMovingAverageKg: last.movingAverageKg,
      weeklyRateKg: slopePerWeek,
      totalChangeKg: totalChange,
      spanDays: spanDays,
      sufficientData: sufficient,
      note: _note(sufficient: sufficient, spanDays: spanDays),
    );
  }

  /// Least-squares slope of the moving average over the last 28 days,
  /// expressed per week. Returns null when there is nothing to fit.
  double? _weeklySlope(List<WeightTrendPoint> series) {
    if (series.length < 3) return null;
    // Only moving averages computed from a complete window describe the trend;
    // the first days of a series average over fewer records and would bias the
    // slope.
    final firstComplete = windowDays - 1;
    final candidate = series.length <= firstComplete
        ? series
        : series.sublist(firstComplete);
    final cutoff = candidate.last.day.subtract(const Duration(days: 28));
    final window = candidate
        .where((WeightTrendPoint p) => p.day.isAfter(cutoff) || p.day == cutoff)
        .toList();
    if (window.length < 3) return null;

    final base = window.first.day;
    final xs = window
        .map((WeightTrendPoint p) => p.day.difference(base).inDays.toDouble())
        .toList();
    final ys = window.map((WeightTrendPoint p) => p.movingAverageKg).toList();
    final meanX = xs.reduce((double a, double b) => a + b) / xs.length;
    final meanY = ys.reduce((double a, double b) => a + b) / ys.length;
    var numerator = 0.0;
    var denominator = 0.0;
    for (var i = 0; i < xs.length; i++) {
      numerator += (xs[i] - meanX) * (ys[i] - meanY);
      denominator += math.pow(xs[i] - meanX, 2).toDouble();
    }
    if (denominator == 0) return null;
    final perDay = numerator / denominator;
    return double.parse((perDay * 7).toStringAsFixed(3));
  }

  String _note({required bool sufficient, required int spanDays}) {
    if (!sufficient) {
      return 'برای تحلیل روند، حداقل چهار ثبت در بازه ده روز لازم است. '
          'تغییرات کوتاه‌مدت می‌تواند ناشی از آب بدن باشد.';
    }
    if (spanDays < 21) {
      return 'بازه ثبت‌شده کوتاه است؛ برای نتیجه‌گیری مطمئن‌تر حداقل سه هفته '
          'ثبت پیوسته توصیه می‌شود.';
    }
    return 'روند بر پایه میانگین متحرک هفتگی محاسبه شده و نوسان آب بدن را '
        'تا حدی هموار می‌کند.';
  }
}
