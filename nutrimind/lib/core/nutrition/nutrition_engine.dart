import 'dart:math' as math;

import 'nutrition_models.dart';

/// Deterministic, explainable nutrition calculator.
///
/// Formulas (documented in docs/nutrition/NUTRITION_ENGINE.md):
/// * BMR  — Mifflin-St Jeor (1990): 10*kg + 6.25*cm - 5*age + s
///   with s = +5 for men, -161 for women. For an unspecified gender the
///   sex-neutral midpoint (-78) is used and the result is marked as less
///   precise: it is an average of the two equations, not a measurement.
/// * TDEE — BMR * activity multiplier (Harris-Benedict activity factors).
/// * Target — TDEE plus/minus a bounded adjustment; safety rules can block
///   the adjustment entirely, in which case maintenance is returned.
/// * Macros — protein per kg of body weight, fat as a share of energy,
///   carbohydrate as the remaining energy.
/// * Fiber — 14 g per 1000 kcal (IOM/NAM adequate intake).
/// * Water — 30 ml/kg plus an activity allowance, capped for safety.
///
/// Every rounding step is explicit so results are reproducible.
class NutritionEngine {
  const NutritionEngine();

  static const String formulaId = 'mifflin_st_jeor_1990';

  /// Mifflin-St Jeor basal metabolic rate in kcal/day.
  static double bmrMifflin({
    required double weightKg,
    required double heightCm,
    required int ageYears,
    required Gender gender,
  }) {
    final base = 10 * weightKg + 6.25 * heightCm - 5 * ageYears;
    return switch (gender) {
      Gender.male => base + 5,
      Gender.female => base - 161,
      Gender.unspecified => base - 78,
    };
  }

  static double tdee({required double bmr, required ActivityLevel activity}) {
    return bmr * activity.multiplier;
  }

  static double bmi({required double weightKg, required double heightCm}) {
    final meters = heightCm / 100;
    return weightKg / (meters * meters);
  }

  /// Healthy weight range for a height (WHO BMI 18.5 - 24.9).
  static ({double minKg, double maxKg}) healthyWeightRange(double heightCm) {
    final meters = heightCm / 100;
    return (minKg: 18.5 * meters * meters, maxKg: 24.9 * meters * meters);
  }

  NutritionEvaluation evaluate(NutritionProfile profile) {
    final issues = <NutritionIssue>[];
    final flags = <SafetyFlag>[];

    _validate(profile, issues, flags);
    if (issues.isNotEmpty || !profile.hasAnthropometrics) {
      return NutritionEvaluation(issues: issues, safetyFlags: flags);
    }

    final weight = profile.weightKg!;
    final height = profile.heightCm!;
    final age = profile.ageYears!;
    final bmiValue = bmi(weightKg: weight, heightCm: height);
    final bmr = bmrMifflin(
      weightKg: weight,
      heightCm: height,
      ageYears: age,
      gender: profile.gender,
    );
    final totalDaily = tdee(bmr: bmr, activity: profile.activity);

    if (profile.gender == Gender.unspecified) {
      flags.add(const SafetyFlag(
        code: 'gender_neutral_bmr',
        message:
            'جنسیت ثبت نشده است؛ BMR با میانگین دو معادله مرد و زن محاسبه شد '
            'و دقت آن کمتر است.',
        severity: SafetySeverity.caution,
      ));
    }

    final adjustment = _energyAdjustment(
      profile: profile,
      bmiValue: bmiValue,
      tdeeValue: totalDaily,
      flags: flags,
    );

    final floorKcal = profile.gender == Gender.male
        ? NutritionSafetyRules.maleFloorKcal
        : NutritionSafetyRules.hardFloorKcal;

    var targetCalories = totalDaily + adjustment;
    if (targetCalories < floorKcal) {
      targetCalories = floorKcal.toDouble();
      flags.add(SafetyFlag(
        code: 'calorie_floor',
        message: 'کالری هدف به کف ایمن '
            + floorKcal.toString()
            + ' کیلوکالری محدود شد.',
        severity: SafetySeverity.caution,
      ));
    }
    if (targetCalories > NutritionSafetyRules.hardCeilingKcal) {
      targetCalories =
          NutritionSafetyRules.hardCeilingKcal.toDouble();
      flags.add(const SafetyFlag(
        code: 'calorie_ceiling',
        message: 'کالری هدف به سقف مجاز محدود شد؛ صحت اطلاعات ورودی را '
            'بررسی کنید.',
        severity: SafetySeverity.caution,
      ));
    }

    final calories = _roundTo(targetCalories, 10);
    final macros = _macros(
      calories: calories,
      weightKg: weight,
      goal: profile.goal,
      diet: profile.diet,
    );
    final fiber = _fiber(calories);
    final water = _water(weightKg: weight, activity: profile.activity);
    final weeklyChange = (calories - totalDaily) * 7 / 7700;

    final targetBmi = profile.targetWeightKg == null
        ? null
        : bmi(weightKg: profile.targetWeightKg!, heightCm: height);

    final autoApplied = adjustment != 0;
    final confidence = _confidence(profile, bmiValue);

    final explanation = _explanation(
      profile: profile,
      bmr: bmr,
      tdeeValue: totalDaily,
      calories: calories,
      adjustment: adjustment,
      macros: macros,
      fiber: fiber,
      water: water,
      flags: flags,
    );

    return NutritionEvaluation(
      safetyFlags: List<SafetyFlag>.unmodifiable(flags),
      targets: NutritionTargets(
        bmrKcal: _round(bmr, 1),
        tdeeKcal: _round(totalDaily, 1),
        calories: calories,
        proteinG: macros.proteinG,
        carbsG: macros.carbsG,
        fatG: macros.fatG,
        fiberG: fiber,
        waterMl: water,
        proteinPercent: macros.proteinPercent,
        carbsPercent: macros.carbsPercent,
        fatPercent: macros.fatPercent,
        bmi: _round(bmiValue, 1),
        targetBmi: targetBmi == null ? null : _round(targetBmi, 1),
        expectedWeeklyChangeKg: _round(weeklyChange, 2),
        autoTargetApplied: autoApplied,
        confidence: confidence,
        formulaId: formulaId,
        dayType: adjustment < 0 ? 'deficit' : (adjustment > 0 ? 'surplus' : 'maintenance'),
        explanation: List<ExplainStep>.unmodifiable(explanation),
        safetyFlags: List<SafetyFlag>.unmodifiable(flags),
      ),
    );
  }

  void _validate(
    NutritionProfile profile,
    List<NutritionIssue> issues,
    List<SafetyFlag> flags,
  ) {
    final age = profile.ageYears;
    final height = profile.heightCm;
    final weight = profile.weightKg;

    if (age == null) {
      issues.add(const NutritionIssue('missing_age', 'سن برای محاسبه لازم است.'));
    } else if (age < NutritionSafetyRules.minAge ||
        age > NutritionSafetyRules.maxAge) {
      issues.add(NutritionIssue(
        'age_out_of_range',
        'سن باید بین '
            + NutritionSafetyRules.minAge.toString()
            + ' و '
            + NutritionSafetyRules.maxAge.toString()
            + ' سال باشد.',
      ));
    }

    if (height == null) {
      issues.add(const NutritionIssue('missing_height', 'قد برای محاسبه لازم است.'));
    } else if (height < NutritionSafetyRules.minHeightCm ||
        height > NutritionSafetyRules.maxHeightCm) {
      issues.add(NutritionIssue(
        'height_out_of_range',
        'قد باید بین '
            + NutritionSafetyRules.minHeightCm.toStringAsFixed(0)
            + ' و '
            + NutritionSafetyRules.maxHeightCm.toStringAsFixed(0)
            + ' سانتی‌متر باشد.',
      ));
    }

    if (weight == null) {
      issues.add(const NutritionIssue('missing_weight', 'وزن برای محاسبه لازم است.'));
    } else if (weight < NutritionSafetyRules.minWeightKg ||
        weight > NutritionSafetyRules.maxWeightKg) {
      issues.add(NutritionIssue(
        'weight_out_of_range',
        'وزن باید بین '
            + NutritionSafetyRules.minWeightKg.toStringAsFixed(0)
            + ' و '
            + NutritionSafetyRules.maxWeightKg.toStringAsFixed(0)
            + ' کیلوگرم باشد.',
      ));
    }

    if (age != null && age < 18) {
      flags.add(const SafetyFlag(
        code: 'minor_profile',
        message: 'برای افراد زیر ۱۸ سال، اهداف کالری خودکار نیستند و نتایج '
            'فقط به‌عنوان تخمین آموزشی ارائه می‌شوند.',
        severity: SafetySeverity.caution,
      ));
    }

    if (profile.mealsPerDay < 1 || profile.mealsPerDay > 8) {
      issues.add(
          const NutritionIssue('meals_out_of_range', 'تعداد وعده باید ۱ تا ۸ باشد.'));
    }

    final target = profile.targetWeightKg;
    if (target != null && (target < 30 || target > 300)) {
      flags.add(const SafetyFlag(
        code: 'target_weight_out_of_range',
        message: 'وزن هدف خارج از محدوده منطقی است و نادیده گرفته شد.',
        severity: SafetySeverity.caution,
      ));
    }
  }

  /// Returns the kcal/day adjustment added to TDEE (negative = deficit).
  double _energyAdjustment({
    required NutritionProfile profile,
    required double bmiValue,
    required double tdeeValue,
    required List<SafetyFlag> flags,
  }) {
    final goal = profile.goal;
    final wantsDeficit = goal == NutritionGoal.loseWeight;
    final wantsSurplus =
        goal == NutritionGoal.gainWeight || goal == NutritionGoal.buildMuscle;

    if (!wantsDeficit && !wantsSurplus) {
      return 0;
    }

    final age = profile.ageYears ?? 0;
    if (age < NutritionSafetyRules.minAgeForAutoTarget) {
      flags.add(const SafetyFlag(
        code: 'minor_no_auto_target',
        message: 'برای افراد زیر ۱۸ سال هدف کاهش یا افزایش وزن خودکار تعیین '
            'نمی‌شود؛ کالری نگهدارنده نمایش داده شده است. برای برنامه دقیق با '
            'متخصص تغذیه مشورت کنید.',
        severity: SafetySeverity.blocking,
        blocksAutoTarget: true,
      ));
      return 0;
    }

    if (profile.pregnantOrLactating) {
      flags.add(const SafetyFlag(
        code: 'pregnancy_no_auto_target',
        message: 'در بارداری و شیردهی کالری هدف خودکار تعیین نمی‌شود. '
            'نیاز شما باید توسط پزشک یا متخصص تغذیه بررسی شود.',
        severity: SafetySeverity.blocking,
        blocksAutoTarget: true,
      ));
      return 0;
    }

    if (profile.hasMedicalCondition) {
      flags.add(const SafetyFlag(
        code: 'medical_condition_no_auto_target',
        message: 'به دلیل شرایط پزشکی، هدف کالری خودکار تعیین نشد. کالری '
            'نگهدارنده نمایش داده می‌شود؛ با متخصص درمان هماهنگ کنید.',
        severity: SafetySeverity.blocking,
        blocksAutoTarget: true,
      ));
      return 0;
    }

    if (wantsDeficit) {
      if (bmiValue < NutritionSafetyRules.minBmiForDeficit) {
        flags.add(const SafetyFlag(
          code: 'underweight_no_deficit',
          message: 'شاخص توده بدنی شما پایین‌تر از محدوده سالم است؛ کاهش وزن '
              'خودکار توصیه نمی‌شود.',
          severity: SafetySeverity.blocking,
          blocksAutoTarget: true,
        ));
        return 0;
      }
      final deficit = switch (bmiValue) {
        >= 30 => 750.0,
        >= 25 => 500.0,
        _ => 250.0,
      };
      final capped = math.min(deficit, NutritionSafetyRules.maxDeficitKcal.toDouble());
      if (tdeeValue - capped < NutritionSafetyRules.hardFloorKcal) {
        return -(tdeeValue - NutritionSafetyRules.hardFloorKcal)
            .clamp(0, capped)
            .toDouble();
      }
      return -capped;
    }

    if (bmiValue >= 27) {
      flags.add(const SafetyFlag(
        code: 'surplus_skipped_high_bmi',
        message: 'با شاخص توده بدنی فعلی، افزایش کالری خودکار توصیه نمی‌شود.',
        severity: SafetySeverity.caution,
        blocksAutoTarget: true,
      ));
      return 0;
    }

    final surplus = goal == NutritionGoal.buildMuscle ? 300.0 : 400.0;
    return math.min(surplus, NutritionSafetyRules.maxSurplusKcal.toDouble());
  }

  ({double proteinG, double fatG, double carbsG, double proteinPercent,
      double carbsPercent, double fatPercent}) _macros({
    required int calories,
    required double weightKg,
    required NutritionGoal goal,
    required DietPattern diet,
  }) {
    var proteinPerKg = switch (goal) {
      NutritionGoal.loseWeight => 1.8,
      NutritionGoal.buildMuscle => 2.0,
      NutritionGoal.gainWeight => 1.6,
      NutritionGoal.maintain => 1.4,
      NutritionGoal.improveQuality => 1.3,
      NutritionGoal.habitControl => 1.2,
    };
    var fatShare = 0.27;
    if (diet == DietPattern.highProtein) {
      proteinPerKg += 0.3;
      fatShare = 0.25;
    } else if (diet == DietPattern.lowCarb) {
      fatShare = 0.33;
    } else if (diet == DietPattern.mediterranean) {
      fatShare = 0.30;
    }

    final maxProteinG =
        calories * NutritionSafetyRules.maxProteinEnergyShare / 4;
    var proteinG = math.min(proteinPerKg * weightKg, maxProteinG);
    proteinG = math.max(proteinG, math.min(40, maxProteinG));

    var fatG = calories * fatShare / 9;
    final minFatG = calories * NutritionSafetyRules.minFatEnergyShare / 9;
    fatG = math.max(fatG, minFatG);

    var carbsG = (calories - proteinG * 4 - fatG * 9) / 4;
    if (carbsG < 0) {
      // Trim fat first, then protein, so energy never becomes negative.
      fatG = math.max(minFatG, (calories - proteinG * 4) / 9);
      carbsG = math.max(0, (calories - proteinG * 4 - fatG * 9) / 4);
    }

    final roundedProtein = _round(proteinG, 1);
    final roundedFat = _round(fatG, 1);
    final roundedCarbs = _round(carbsG, 1);
    return (
      proteinG: roundedProtein,
      fatG: roundedFat,
      carbsG: roundedCarbs,
      proteinPercent: _round(roundedProtein * 4 / calories * 100, 1),
      carbsPercent: _round(roundedCarbs * 4 / calories * 100, 1),
      fatPercent: _round(roundedFat * 9 / calories * 100, 1),
    );
  }

  double _fiber(int calories) {
    final grams = calories * 14 / 1000;
    return _round(grams.clamp(15, 40).toDouble(), 1);
  }

  int _water({required double weightKg, required ActivityLevel activity}) {
    final bonus = switch (activity) {
      ActivityLevel.sedentary => 0,
      ActivityLevel.light => 250,
      ActivityLevel.moderate => 500,
      ActivityLevel.active => 750,
      ActivityLevel.veryActive => 1000,
    };
    final ml = weightKg * 30 + bonus;
    return _roundTo(ml.clamp(1500, 4000).toDouble(), 50);
  }

  double _confidence(NutritionProfile profile, double bmiValue) {
    var score = 0.95;
    if (profile.gender == Gender.unspecified) score -= 0.2;
    if (profile.targetWeightKg == null) score -= 0.05;
    if (profile.weightKg! > 200 || profile.weightKg! < 40) score -= 0.05;
    if (bmiValue > 45 || bmiValue < 15) score -= 0.05;
    return _round(score.clamp(0.3, 0.99).toDouble(), 2);
  }

  List<ExplainStep> _explanation({
    required NutritionProfile profile,
    required double bmr,
    required double tdeeValue,
    required int calories,
    required double adjustment,
    required ({double proteinG, double fatG, double carbsG,
        double proteinPercent, double carbsPercent, double fatPercent}) macros,
    required double fiber,
    required int water,
    required List<SafetyFlag> flags,
  }) {
    final steps = <ExplainStep>[];
    final genderLabel = switch (profile.gender) {
      Gender.male => 'مرد',
      Gender.female => 'زن',
      Gender.unspecified => 'نامشخص (میانگین)',
    };
    steps.add(ExplainStep(
      title: 'متابولیسم پایه (BMR)',
      detail: 'با فرمول Mifflin-St Jeor برای '
          + genderLabel +
          '، وزن '
          + profile.weightKg!.toStringAsFixed(1) +
          ' کیلوگرم، قد '
          + profile.heightCm!.toStringAsFixed(0) +
          ' سانتی‌متر و سن '
          + profile.ageYears!.toString() +
          ' سال محاسبه شد: '
          + _round(bmr, 0).toStringAsFixed(0) +
          ' کیلوکالری.',
      formula: '10×وزن + 6.25×قد − 5×سن + ثابت جنسیت',
    ));
    steps.add(ExplainStep(
      title: 'کالری نگهدارنده (TDEE)',
      detail: 'BMR در ضریب فعالیت '
          + profile.activity.multiplier.toStringAsFixed(3) +
          ' ضرب شد و '
          + _round(tdeeValue, 0).toStringAsFixed(0) +
          ' کیلوکالری به‌دست آمد.',
      formula: 'BMR × ضریب فعالیت',
    ));
    if (adjustment == 0) {
      steps.add(ExplainStep(
        title: 'هدف کالری',
        detail: flags.any((SafetyFlag f) => f.blocksAutoTarget)
            ? 'به دلیل محدودیت ایمنی، هدف روی کالری نگهدارنده تنظیم شد: '
                + calories.toString() + ' کیلوکالری.'
            : 'هدف روی کالری نگهدارنده تنظیم شد: '
                + calories.toString() + ' کیلوکالری.',
      ));
    } else {
      steps.add(ExplainStep(
        title: 'هدف کالری',
        detail: (adjustment < 0 ? 'کسری ' : 'مازاد ')
            + _round(adjustment.abs(), 0).toStringAsFixed(0) +
            ' کیلوکالری اعمال شد و هدف '
            + calories.toString() +
            ' کیلوکالری شد (گرد شده به نزدیک‌ترین ۱۰).',
      ));
    }
    steps.add(ExplainStep(
      title: 'پروتئین',
      detail: 'بر اساس وزن بدن و نوع هدف '
          + macros.proteinG.toStringAsFixed(1) +
          ' گرم تعیین شد ('
          + macros.proteinPercent.toStringAsFixed(1) +
          ' درصد انرژی).',
    ));
    steps.add(ExplainStep(
      title: 'چربی',
      detail: 'بر اساس سهم انرژی انتخاب‌شده '
          + macros.fatG.toStringAsFixed(1) +
          ' گرم شد ('
          + macros.fatPercent.toStringAsFixed(1) +
          ' درصد انرژی).',
    ));
    steps.add(ExplainStep(
      title: 'کربوهیدرات',
      detail: 'باقی‌مانده انرژی پس از پروتئین و چربی: '
          + macros.carbsG.toStringAsFixed(1) +
          ' گرم ('
          + macros.carbsPercent.toStringAsFixed(1) +
          ' درصد انرژی).',
    ));
    steps.add(ExplainStep(
      title: 'فیبر',
      detail: 'بر پایه ۱۴ گرم فیبر به ازای هر ۱۰۰۰ کیلوکالری: '
          + fiber.toStringAsFixed(1) + ' گرم.',
    ));
    steps.add(ExplainStep(
      title: 'آب',
      detail: 'بر پایه ۳۰ میلی‌لیتر به ازای هر کیلوگرم وزن بدن به‌همراه '
          'پاداش فعالیت: '
          + water.toString() + ' میلی‌لیتر.',
    ));
    return steps;
  }

  static double _round(double value, int digits) {
    final factor = math.pow(10, digits).toDouble();
    return (value * factor).roundToDouble() / factor;
  }

  static int _roundTo(double value, int step) {
    return (value / step).round() * step;
  }
}
