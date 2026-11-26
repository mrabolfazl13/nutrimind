import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/nutrition/nutrition_engine.dart';
import 'package:nutrimind/core/nutrition/nutrition_models.dart';
import 'package:nutrimind/core/nutrition/nutrients.dart';

/// 6 goals x 5 activity levels x 5 body profiles = 150 independent scenarios.
/// Each case is its own test so failures point at the exact scenario.
void main() {
  const engine = NutritionEngine();

  final bodies = <_Body>[
    const _Body('underweight-teen-female', 19, Gender.female, 170, 52, 55),
    const _Body('normal-adult-male', 32, Gender.male, 178, 74, 72),
    const _Body('overweight-adult-female', 44, Gender.female, 163, 78, 68),
    const _Body('obese-older-male', 58, Gender.male, 172, 102, 85),
    const _Body('minor-male', 16, Gender.male, 175, 65, 70),
  ];

  for (final goal in NutritionGoal.values) {
    for (final activity in ActivityLevel.values) {
      for (final body in bodies) {
        final name = 'matrix ' + [
          goal.name,
          activity.name,
          body.label,
        ].join(' / ');

        test(name, () {
          final profile = NutritionProfile(
            ageYears: body.age,
            gender: body.gender,
            heightCm: body.height,
            weightKg: body.weight,
            targetWeightKg: body.target,
            activity: activity,
            goal: goal,
          );
          final result = engine.evaluate(profile);
          final targets = result.targets;
          expect(targets, isNotNull, reason: 'targets must be computed');
          final t = targets!;

          // Sanity of the derived anthropometrics.
          expect(
            t.bmi,
            closeTo(
              NutritionEngine.bmi(
                weightKg: body.weight,
                heightCm: body.height,
              ),
              0.1,
            ),
          );

          // Calorie bounds and rounding discipline.
          expect(t.calories % 10, 0);
          expect(t.calories, greaterThanOrEqualTo(1200));
          expect(t.calories, lessThanOrEqualTo(4500));

          // Macros are non negative and consistent with the calorie target.
          expect(t.proteinG, greaterThanOrEqualTo(0));
          expect(t.fatG, greaterThanOrEqualTo(0));
          expect(t.carbsG, greaterThanOrEqualTo(0));
          final energy = energyFromMacros(
            proteinG: t.proteinG,
            carbsG: t.carbsG,
            fatG: t.fatG,
          );
          expect(energy, closeTo(t.calories, 2));

          // Micronutrient and hydration targets stay inside safe bounds.
          expect(t.fiberG, inInclusiveRange(15, 40));
          expect(t.waterMl % 50, 0);
          expect(t.waterMl, inInclusiveRange(1500, 4000));

          // Energy shares stay within documented limits.
          expect(t.proteinPercent, lessThanOrEqualTo(40.1));
          expect(t.fatPercent, greaterThanOrEqualTo(19.9));

          // Goal direction is respected unless a safety rule intervenes.
          if (goal == NutritionGoal.loseWeight && t.autoTargetApplied) {
            expect(t.calories, lessThanOrEqualTo(t.tdeeKcal + 5));
          }
          if ((goal == NutritionGoal.gainWeight ||
                  goal == NutritionGoal.buildMuscle) &&
              t.autoTargetApplied) {
            expect(t.calories, greaterThanOrEqualTo(t.tdeeKcal - 5));
          }
          if (goal == NutritionGoal.maintain ||
              goal == NutritionGoal.improveQuality ||
              goal == NutritionGoal.habitControl) {
            expect(t.autoTargetApplied, isFalse);
            expect((t.calories - t.tdeeKcal).abs(), lessThanOrEqualTo(5));
          }

          // Safety gates.
          if (body.age < 18) {
            final codes = t.safetyFlags.map((SafetyFlag f) => f.code);
            expect(codes, contains('minor_profile'));
            if (goal == NutritionGoal.loseWeight ||
                goal == NutritionGoal.gainWeight ||
                goal == NutritionGoal.buildMuscle) {
              expect(t.autoTargetApplied, isFalse);
              expect(codes, contains('minor_no_auto_target'));
            }
          }
          if (goal == NutritionGoal.loseWeight && t.bmi < 18.5) {
            expect(t.autoTargetApplied, isFalse);
          }

          // Explainability and confidence are always present.
          expect(t.explanation, isNotEmpty);
          expect(t.confidence, inInclusiveRange(0.3, 0.99));
          expect(t.formulaId, NutritionEngine.formulaId);

          // Determinism.
          final again = engine.evaluate(profile).targets!;
          expect(again.calories, t.calories);
          expect(again.proteinG, t.proteinG);
          expect(again.fatG, t.fatG);
          expect(again.carbsG, t.carbsG);
          expect(again.waterMl, t.waterMl);
        });
      }
    }
  }

  group('diet patterns', () {
    for (final diet in DietPattern.values) {
      test('diet pattern ' + diet.name + ' stays within macro limits', () {
        final result = engine.evaluate(NutritionProfile(
          ageYears: 30,
          gender: Gender.male,
          heightCm: 180,
          weightKg: 90,
          activity: ActivityLevel.moderate,
          goal: NutritionGoal.loseWeight,
          diet: diet,
        ));
        final t = result.targets!;
        expect(t.proteinPercent, lessThanOrEqualTo(40.1));
        expect(t.fatPercent, greaterThanOrEqualTo(19.9));
        expect(
          energyFromMacros(
            proteinG: t.proteinG,
            carbsG: t.carbsG,
            fatG: t.fatG,
          ),
          closeTo(t.calories, 2),
        );
      });
    }
  });
}

class _Body {
  const _Body(
    this.label,
    this.age,
    this.gender,
    this.height,
    this.weight,
    this.target,
  );

  final String label;
  final int age;
  final Gender gender;
  final double height;
  final double weight;
  final double target;
}
