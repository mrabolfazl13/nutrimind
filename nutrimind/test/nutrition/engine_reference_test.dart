import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/nutrition_engine.dart';
import 'package:nutrimind/core/nutrition/nutrition_models.dart';

void main() {
  const engine = NutritionEngine();

  group('BMR (Mifflin-St Jeor)', () {
    test('male reference value', () {
      final value = NutritionEngine.bmrMifflin(
        weightKg: 80,
        heightCm: 180,
        ageYears: 30,
        gender: Gender.male,
      );
      expect(value, closeTo(1780, 0.001));
    });

    test('female reference value', () {
      final value = NutritionEngine.bmrMifflin(
        weightKg: 60,
        heightCm: 165,
        ageYears: 25,
        gender: Gender.female,
      );
      expect(value, closeTo(1345.25, 0.001));
    });

    test('unspecified gender is the neutral midpoint', () {
      final male = NutritionEngine.bmrMifflin(
        weightKg: 70,
        heightCm: 175,
        ageYears: 40,
        gender: Gender.male,
      );
      final female = NutritionEngine.bmrMifflin(
        weightKg: 70,
        heightCm: 175,
        ageYears: 40,
        gender: Gender.female,
      );
      final neutral = NutritionEngine.bmrMifflin(
        weightKg: 70,
        heightCm: 175,
        ageYears: 40,
        gender: Gender.unspecified,
      );
      expect(neutral, closeTo((male + female) / 2, 0.001));
    });

    test('BMI reference value', () {
      expect(
        NutritionEngine.bmi(weightKg: 80, heightCm: 180),
        closeTo(24.691, 0.001),
      );
    });

    test('healthy weight range follows WHO BMI band', () {
      final range = NutritionEngine.healthyWeightRange(180);
      expect(range.minKg, closeTo(59.94, 0.01));
      expect(range.maxKg, closeTo(80.676, 0.01));
    });
  });

  group('full evaluation reference values', () {
    test('male, 30y, 180cm, 80kg, light activity, weight loss', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 30,
        gender: Gender.male,
        heightCm: 180,
        weightKg: 80,
        targetWeightKg: 75,
        activity: ActivityLevel.light,
        goal: NutritionGoal.loseWeight,
      ));
      final targets = result.targets;
      expect(targets, isNotNull);
      expect(targets!.bmrKcal, closeTo(1780, 0.01));
      expect(targets.tdeeKcal, closeTo(2447.5, 0.01));
      expect(targets.bmi, closeTo(24.7, 0.01));
      expect(targets.calories, 2200);
      expect(targets.proteinG, closeTo(144, 0.01));
      expect(targets.fatG, closeTo(66, 0.01));
      expect(targets.carbsG, closeTo(257.5, 0.01));
      expect(targets.fiberG, closeTo(30.8, 0.01));
      expect(targets.waterMl, 2650);
      expect(targets.expectedWeeklyChangeKg, closeTo(-0.23, 0.001));
      expect(targets.autoTargetApplied, isTrue);
      expect(targets.dayType, 'deficit');
      expect(targets.formulaId, NutritionEngine.formulaId);
      expect(targets.targetBmi, closeTo(23.1, 0.01));
    });

    test('female, 25y, 165cm, 60kg, moderate activity, maintenance', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 25,
        gender: Gender.female,
        heightCm: 165,
        weightKg: 60,
        activity: ActivityLevel.moderate,
        goal: NutritionGoal.maintain,
      ));
      final targets = result.targets!;
      expect(targets.bmrKcal, closeTo(1345.25, 0.1));
      expect(targets.tdeeKcal, closeTo(2085.14, 0.1));
      expect(targets.calories, 2090);
      expect(targets.proteinG, closeTo(84, 0.01));
      expect(targets.fatG, closeTo(62.7, 0.01));
      expect(targets.carbsG, closeTo(297.4, 0.01));
      expect(targets.autoTargetApplied, isFalse);
      expect(targets.dayType, 'maintenance');
    });

    test('muscle gain adds a moderate surplus', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 28,
        gender: Gender.male,
        heightCm: 178,
        weightKg: 72,
        activity: ActivityLevel.active,
        goal: NutritionGoal.buildMuscle,
      ));
      final targets = result.targets!;
      expect(targets.dayType, 'surplus');
      expect(targets.calories, greaterThan(targets.tdeeKcal.floor()));
      expect(targets.calories - targets.tdeeKcal, closeTo(300, 10));
    });
  });

  group('data validation', () {
    test('missing anthropometrics yields issues, not guesses', () {
      final result = engine.evaluate(const NutritionProfile(
        activity: ActivityLevel.light,
      ));
      expect(result.targets, isNull);
      expect(result.isComplete, isFalse);
      expect(
        result.issues.map((NutritionIssue i) => i.code).toSet(),
        containsAll(<String>['missing_age', 'missing_height', 'missing_weight']),
      );
    });

    test('out of range values are rejected', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 8,
        heightCm: 100,
        weightKg: 500,
      ));
      expect(result.targets, isNull);
      expect(
        result.issues.map((NutritionIssue i) => i.code).toSet(),
        containsAll(<String>[
          'age_out_of_range',
          'height_out_of_range',
          'weight_out_of_range',
        ]),
      );
    });
  });

  group('safety rules', () {
    test('minors never receive an automatic deficit', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 16,
        gender: Gender.female,
        heightCm: 160,
        weightKg: 65,
        goal: NutritionGoal.loseWeight,
      ));
      final targets = result.targets!;
      expect(targets.autoTargetApplied, isFalse);
      expect(
        targets.safetyFlags.map((SafetyFlag f) => f.code),
        contains('minor_no_auto_target'),
      );
    });

    test('pregnancy blocks automatic targets', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 30,
        gender: Gender.female,
        heightCm: 165,
        weightKg: 75,
        goal: NutritionGoal.loseWeight,
        pregnantOrLactating: true,
      ));
      final targets = result.targets!;
      expect(targets.autoTargetApplied, isFalse);
      expect(
        targets.safetyFlags.map((SafetyFlag f) => f.code),
        contains('pregnancy_no_auto_target'),
      );
    });

    test('medical condition blocks automatic targets', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 45,
        gender: Gender.male,
        heightCm: 175,
        weightKg: 95,
        goal: NutritionGoal.loseWeight,
        hasMedicalCondition: true,
      ));
      final targets = result.targets!;
      expect(targets.autoTargetApplied, isFalse);
    });

    test('underweight profiles never get a deficit', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 24,
        gender: Gender.female,
        heightCm: 170,
        weightKg: 50,
        goal: NutritionGoal.loseWeight,
      ));
      final targets = result.targets!;
      expect(targets.bmi, lessThan(18.5));
      expect(targets.autoTargetApplied, isFalse);
      expect(
        targets.safetyFlags.map((SafetyFlag f) => f.code),
        contains('underweight_no_deficit'),
      );
    });

    test('calorie target respects the gender specific floor', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 60,
        gender: Gender.female,
        heightCm: 150,
        weightKg: 45,
        activity: ActivityLevel.sedentary,
        goal: NutritionGoal.loseWeight,
      ));
      final targets = result.targets!;
      expect(targets.calories, greaterThanOrEqualTo(1200));
    });

    test('absurd surplus is capped and flagged', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 20,
        gender: Gender.male,
        heightCm: 230,
        weightKg: 300,
        activity: ActivityLevel.veryActive,
        goal: NutritionGoal.gainWeight,
      ));
      final targets = result.targets!;
      expect(targets.calories, lessThanOrEqualTo(4500));
      expect(
        targets.safetyFlags.map((SafetyFlag f) => f.code),
        contains('calorie_ceiling'),
      );
    });

    test('high BMI skips the automatic surplus', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 35,
        gender: Gender.male,
        heightCm: 170,
        weightKg: 95,
        goal: NutritionGoal.gainWeight,
      ));
      final targets = result.targets!;
      expect(targets.autoTargetApplied, isFalse);
      expect(
        targets.safetyFlags.map((SafetyFlag f) => f.code),
        contains('surplus_skipped_high_bmi'),
      );
    });
  });

  group('explainability', () {
    test('explanation covers BMR, TDEE, calories and macros', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 32,
        gender: Gender.male,
        heightCm: 182,
        weightKg: 88,
        goal: NutritionGoal.loseWeight,
      ));
      final titles = result.targets!.explanation
          .map((ExplainStep s) => s.title)
          .toList();
      expect(titles, contains('متابولیسم پایه (BMR)'));
      expect(titles, contains('کالری نگهدارنده (TDEE)'));
      expect(titles, contains('هدف کالری'));
      expect(titles, contains('پروتئین'));
      expect(titles, contains('چربی'));
      expect(titles, contains('کربوهیدرات'));
      expect(titles, contains('آب'));
    });

    test('confidence is lower when gender is unknown', () {
      final known = engine.evaluate(const NutritionProfile(
        ageYears: 30,
        gender: Gender.male,
        heightCm: 180,
        weightKg: 80,
      ));
      final unknown = engine.evaluate(const NutritionProfile(
        ageYears: 30,
        gender: Gender.unspecified,
        heightCm: 180,
        weightKg: 80,
      ));
      expect(
        unknown.targets!.confidence,
        lessThan(known.targets!.confidence),
      );
      expect(
        unknown.targets!.safetyFlags.map((SafetyFlag f) => f.code),
        contains('gender_neutral_bmr'),
      );
    });

    test('macro percentages add up to approximately 100', () {
      final result = engine.evaluate(const NutritionProfile(
        ageYears: 27,
        gender: Gender.female,
        heightCm: 168,
        weightKg: 62,
        activity: ActivityLevel.moderate,
        goal: NutritionGoal.loseWeight,
        diet: DietPattern.highProtein,
      ));
      final targets = result.targets!;
      final sum = targets.proteinPercent +
          targets.carbsPercent +
          targets.fatPercent;
      expect(sum, closeTo(100, 1.0));
    });

    test('evaluation is deterministic', () {
      const profile = NutritionProfile(
        ageYears: 41,
        gender: Gender.male,
        heightCm: 174,
        weightKg: 82,
        activity: ActivityLevel.active,
        goal: NutritionGoal.loseWeight,
        diet: DietPattern.mediterranean,
      );
      final first = engine.evaluate(profile).targets!;
      final second = engine.evaluate(profile).targets!;
      expect(first.calories, second.calories);
      expect(first.proteinG, second.proteinG);
      expect(first.carbsG, second.carbsG);
      expect(first.fatG, second.fatG);
      expect(first.waterMl, second.waterMl);
    });
  });
}
