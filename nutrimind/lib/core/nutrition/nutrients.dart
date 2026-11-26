import 'dart:math' as math;

/// Macro and micro nutrient values for a concrete amount of food.
class Nutrients {
  const Nutrients({
    this.calories = 0,
    this.proteinG = 0,
    this.carbsG = 0,
    this.fatG = 0,
    this.fiberG = 0,
    this.sugarG = 0,
    this.sodiumMg = 0,
  });

  final double calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final double sugarG;
  final double sodiumMg;

  static const Nutrients zero = Nutrients();

  Nutrients operator +(Nutrients other) => Nutrients(
        calories: calories + other.calories,
        proteinG: proteinG + other.proteinG,
        carbsG: carbsG + other.carbsG,
        fatG: fatG + other.fatG,
        fiberG: fiberG + other.fiberG,
        sugarG: sugarG + other.sugarG,
        sodiumMg: sodiumMg + other.sodiumMg,
      );

  Nutrients operator -(Nutrients other) => Nutrients(
        calories: calories - other.calories,
        proteinG: proteinG - other.proteinG,
        carbsG: carbsG - other.carbsG,
        fatG: fatG - other.fatG,
        fiberG: fiberG - other.fiberG,
        sugarG: sugarG - other.sugarG,
        sodiumMg: sodiumMg - other.sodiumMg,
      );

  /// Scales a per-100 g value to [grams] of food.
  Nutrients forGrams(double grams) {
    final factor = grams / 100;
    return Nutrients(
      calories: calories * factor,
      proteinG: proteinG * factor,
      carbsG: carbsG * factor,
      fatG: fatG * factor,
      fiberG: fiberG * factor,
      sugarG: sugarG * factor,
      sodiumMg: sodiumMg * factor,
    );
  }

  /// Values rounded for display: kcal to 1, macros to 0.1 g, sodium to 1 mg.
  Nutrients rounded() => Nutrients(
        calories: _round(calories, 1),
        proteinG: _round(proteinG, 1),
        carbsG: _round(carbsG, 1),
        fatG: _round(fatG, 1),
        fiberG: _round(fiberG, 1),
        sugarG: _round(sugarG, 1),
        sodiumMg: _round(sodiumMg, 0),
      );

  static double _round(double value, int digits) {
    final factor = math.pow(10, digits).toDouble();
    return (value * factor).roundToDouble() / factor;
  }

  @override
  String toString() => 'Nutrients(kcal: ' +
      calories.toStringAsFixed(1) +
      ', p: ' +
      proteinG.toStringAsFixed(1) +
      ', c: ' +
      carbsG.toStringAsFixed(1) +
      ', f: ' +
      fatG.toStringAsFixed(1) +
      ')';
}

/// Net energy implied by macronutrients (4/4/9 kcal per gram).
double energyFromMacros({
  required double proteinG,
  required double carbsG,
  required double fatG,
}) {
  return proteinG * 4 + carbsG * 4 + fatG * 9;
}
