import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/adherence.dart';

void main() {
  const calculator = AdherenceCalculator();
  final start = DateTime(2026, 2, 1);

  test('empty history is reported honestly', () {
    final report = calculator.calculate(
      days: const <DailyTotals>[],
      calorieTarget: 2000,
      proteinTargetG: 120,
    );
    expect(report.daysObserved, 0);
    expect(report.averageCalories, isNull);
    expect(report.notes, isNotEmpty);
  });

  test('compliant week scores high', () {
    final days = <DailyTotals>[
      for (var i = 0; i < 7; i++)
        DailyTotals(
          day: start.add(Duration(days: i)),
          calories: 2000,
          proteinG: 125,
          logged: true,
        ),
    ];
    final report = calculator.calculate(
      days: days,
      calorieTarget: 2000,
      proteinTargetG: 120,
    );
    expect(report.loggingRate, 1);
    expect(report.calorieComplianceRate, 1);
    expect(report.proteinComplianceRate, 1);
  });

  test('missing days lower the logging rate without judging the user', () {
    final days = <DailyTotals>[
      for (var i = 0; i < 7; i++)
        DailyTotals(
          day: start.add(Duration(days: i)),
          calories: i < 3 ? 2000 : 0,
          proteinG: i < 3 ? 120 : 0,
          logged: i < 3,
        ),
    ];
    final report = calculator.calculate(
      days: days,
      calorieTarget: 2000,
      proteinTargetG: 120,
    );
    expect(report.daysLogged, 3);
    expect(report.loggingRate, closeTo(0.429, 0.001));
    expect(report.notes, isNotEmpty);
  });

  test('very low intake is flagged as unsustainable', () {
    final days = <DailyTotals>[
      for (var i = 0; i < 5; i++)
        DailyTotals(
          day: start.add(Duration(days: i)),
          calories: 900,
          proteinG: 60,
          logged: true,
        ),
    ];
    final report = calculator.calculate(
      days: days,
      calorieTarget: 2000,
      proteinTargetG: 120,
    );
    expect(
      report.notes.any((String n) => n.contains('کاهش شدید')),
      isTrue,
    );
  });
}
