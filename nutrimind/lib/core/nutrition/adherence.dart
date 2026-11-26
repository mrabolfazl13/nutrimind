class DailyTotals {
  const DailyTotals({
    required this.day,
    required this.calories,
    required this.proteinG,
    required this.logged,
  });

  final DateTime day;
  final double calories;
  final double proteinG;
  final bool logged;
}

class AdherenceReport {
  const AdherenceReport({
    required this.daysObserved,
    required this.daysLogged,
    required this.loggingRate,
    required this.averageCalories,
    required this.calorieComplianceRate,
    required this.averageProteinG,
    required this.proteinComplianceRate,
    required this.notes,
  });

  final int daysObserved;
  final int daysLogged;
  final double loggingRate;
  final double? averageCalories;
  final double? calorieComplianceRate;
  final double? averageProteinG;
  final double? proteinComplianceRate;
  final List<String> notes;
}

/// Adherence is descriptive, never a judgement of the person.
class AdherenceCalculator {
  const AdherenceCalculator();

  AdherenceReport calculate({
    required List<DailyTotals> days,
    required int calorieTarget,
    required double proteinTargetG,
    double tolerance = 0.10,
  }) {
    if (days.isEmpty) {
      return const AdherenceReport(
        daysObserved: 0,
        daysLogged: 0,
        loggingRate: 0,
        averageCalories: null,
        calorieComplianceRate: null,
        averageProteinG: null,
        proteinComplianceRate: null,
        notes: <String>['داده‌ای برای تحلیل پایبندی وجود ندارد.'],
      );
    }

    final logged = days.where((DailyTotals d) => d.logged).toList();
    final notes = <String>[];
    if (logged.isEmpty) {
      return AdherenceReport(
        daysObserved: days.length,
        daysLogged: 0,
        loggingRate: 0,
        averageCalories: null,
        calorieComplianceRate: null,
        averageProteinG: null,
        proteinComplianceRate: null,
        notes: const <String>['در این بازه هیچ وعده‌ای ثبت نشده است.'],
      );
    }

    final avgCalories =
        logged.map((DailyTotals d) => d.calories).reduce((double a, double b) => a + b) /
            logged.length;
    final avgProtein =
        logged.map((DailyTotals d) => d.proteinG).reduce((double a, double b) => a + b) /
            logged.length;

    final inCalorieRange = logged.where((DailyTotals d) {
      if (calorieTarget <= 0) return false;
      final diff = (d.calories - calorieTarget).abs() / calorieTarget;
      return diff <= tolerance;
    }).length;

    final proteinReached = logged.where((DailyTotals d) {
      if (proteinTargetG <= 0) return false;
      return d.proteinG >= proteinTargetG * 0.9;
    }).length;

    final loggingRate = days.isEmpty ? 0.0 : logged.length / days.length;
    if (loggingRate < 0.6) {
      notes.add('کمتر از ۶۰ درصد روزها ثبت شده است؛ تحلیل‌ها تقریبی هستند.');
    }
    if (avgCalories < calorieTarget * 0.7) {
      notes.add('میانگین کالری به‌طور محسوسی کمتر از هدف است؛ کاهش شدید '
          'کالری پایدار نیست.');
    }
    if (avgCalories > calorieTarget * 1.3) {
      notes.add('میانگین کالری به‌طور محسوسی بیشتر از هدف است.');
    }

    return AdherenceReport(
      daysObserved: days.length,
      daysLogged: logged.length,
      loggingRate: double.parse(loggingRate.toStringAsFixed(3)),
      averageCalories: double.parse(avgCalories.toStringAsFixed(1)),
      calorieComplianceRate:
          double.parse((inCalorieRange / logged.length).toStringAsFixed(3)),
      averageProteinG: double.parse(avgProtein.toStringAsFixed(1)),
      proteinComplianceRate:
          double.parse((proteinReached / logged.length).toStringAsFixed(3)),
      notes: List<String>.unmodifiable(notes),
    );
  }
}
