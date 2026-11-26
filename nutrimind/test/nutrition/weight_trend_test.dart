import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/weight_trend.dart';

void main() {
  const analyzer = WeightTrendAnalyzer();
  final start = DateTime(2026, 1, 1);

  test('empty input returns the empty trend', () {
    final trend = analyzer.analyze(const <WeightPoint>[]);
    expect(trend.series, isEmpty);
    expect(trend.lastWeightKg, isNull);
    expect(trend.sufficientData, isFalse);
  });

  test('invalid weights are ignored', () {
    final trend = analyzer.analyze(<WeightPoint>[
      WeightPoint(day: start, weightKg: 0),
      WeightPoint(day: start.add(const Duration(days: 1)), weightKg: 80),
    ]);
    expect(trend.series.length, 1);
    expect(trend.lastWeightKg, 80);
  });

  test('duplicate days keep the last record', () {
    final trend = analyzer.analyze(<WeightPoint>[
      WeightPoint(day: start, weightKg: 80),
      WeightPoint(day: start.add(const Duration(hours: 5)), weightKg: 80.4),
    ]);
    expect(trend.series.length, 1);
    expect(trend.lastWeightKg, 80.4);
  });

  test('moving average smooths daily fluctuation', () {
    final points = <WeightPoint>[
      for (var i = 0; i < 7; i++)
        WeightPoint(
          day: start.add(Duration(days: i)),
          weightKg: 80 + (i.isEven ? 0.5 : -0.5),
        ),
    ];
    final trend = analyzer.analyze(points);
    expect(trend.lastMovingAverageKg, closeTo(80, 0.2));
  });

  test('downward trend produces a negative weekly rate', () {
    final points = <WeightPoint>[
      for (var i = 0; i < 28; i++)
        WeightPoint(
          day: start.add(Duration(days: i)),
          weightKg: 90 - i * 0.1,
        ),
    ];
    final trend = analyzer.analyze(points);
    expect(trend.sufficientData, isTrue);
    expect(trend.weeklyRateKg, isNotNull);
    expect(trend.weeklyRateKg!, closeTo(-0.7, 0.01));
    expect(trend.totalChangeKg, closeTo(-2.7, 0.001));
  });

  test('short history is reported as insufficient', () {
    final trend = analyzer.analyze(<WeightPoint>[
      WeightPoint(day: start, weightKg: 80),
      WeightPoint(day: start.add(const Duration(days: 1)), weightKg: 79.8),
    ]);
    expect(trend.sufficientData, isFalse);
    expect(trend.note, isNotEmpty);
  });
}
