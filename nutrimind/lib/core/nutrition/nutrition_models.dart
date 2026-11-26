/// Domain model for the nutrition engine.
///
/// Everything here is pure Dart: the engine must stay independent from
/// Flutter, the database and any AI provider so it can be trusted and tested.
library;

enum Gender {
  male,
  female,
  unspecified;

  static Gender fromCode(String? code) {
    for (final value in Gender.values) {
      if (value.name == code) return value;
    }
    return Gender.unspecified;
  }
}

enum ActivityLevel {
  sedentary,
  light,
  moderate,
  active,
  veryActive;

  /// Multipliers from the Harris-Benedict activity classification, the
  /// de-facto standard used by Mifflin-St Jeor implementations.
  double get multiplier => switch (this) {
        ActivityLevel.sedentary => 1.2,
        ActivityLevel.light => 1.375,
        ActivityLevel.moderate => 1.55,
        ActivityLevel.active => 1.725,
        ActivityLevel.veryActive => 1.9,
      };

  static ActivityLevel fromCode(String? code) {
    for (final value in ActivityLevel.values) {
      if (value.name == code) return value;
    }
    return ActivityLevel.light;
  }
}

enum NutritionGoal {
  loseWeight,
  gainWeight,
  maintain,
  buildMuscle,
  improveQuality,
  habitControl;

  static NutritionGoal fromCode(String? code) {
    for (final value in NutritionGoal.values) {
      if (value.name == code) return value;
    }
    return NutritionGoal.maintain;
  }
}

enum DietPattern {
  balanced,
  vegetarian,
  vegan,
  lowCarb,
  highProtein,
  mediterranean;

  static DietPattern fromCode(String? code) {
    for (final value in DietPattern.values) {
      if (value.name == code) return value;
    }
    return DietPattern.balanced;
  }
}

/// A single explainable statement shown to the user.
class ExplainStep {
  const ExplainStep({
    required this.title,
    required this.detail,
    this.formula,
  });

  final String title;
  final String detail;
  final String? formula;
}

enum SafetySeverity { info, caution, blocking }

/// A safety rule that changed (or blocked) automatic targets.
class SafetyFlag {
  const SafetyFlag({
    required this.code,
    required this.message,
    required this.severity,
    this.blocksAutoTarget = false,
  });

  final String code;
  final String message;
  final SafetySeverity severity;
  final bool blocksAutoTarget;
}

class NutritionIssue {
  const NutritionIssue(this.code, this.message);

  final String code;
  final String message;
}

/// Input of the engine. Unknown values stay null instead of being guessed.
class NutritionProfile {
  const NutritionProfile({
    this.ageYears,
    this.gender = Gender.unspecified,
    this.heightCm,
    this.weightKg,
    this.targetWeightKg,
    this.activity = ActivityLevel.light,
    this.goal = NutritionGoal.maintain,
    this.diet = DietPattern.balanced,
    this.mealsPerDay = 3,
    this.hasMedicalCondition = false,
    this.pregnantOrLactating = false,
  });

  final int? ageYears;
  final Gender gender;
  final double? heightCm;
  final double? weightKg;
  final double? targetWeightKg;
  final ActivityLevel activity;
  final NutritionGoal goal;
  final DietPattern diet;
  final int mealsPerDay;
  final bool hasMedicalCondition;
  final bool pregnantOrLactating;

  bool get hasAnthropometrics =>
      heightCm != null && weightKg != null && ageYears != null;
}

/// The computed daily targets. All values are deterministic for a given input.
class NutritionTargets {
  const NutritionTargets({
    required this.bmrKcal,
    required this.tdeeKcal,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.waterMl,
    required this.proteinPercent,
    required this.carbsPercent,
    required this.fatPercent,
    required this.bmi,
    required this.targetBmi,
    required this.expectedWeeklyChangeKg,
    required this.autoTargetApplied,
    required this.confidence,
    required this.formulaId,
    required this.dayType,
    required this.explanation,
    required this.safetyFlags,
  });

  final double bmrKcal;
  final double tdeeKcal;
  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final int waterMl;
  final double proteinPercent;
  final double carbsPercent;
  final double fatPercent;
  final double bmi;
  final double? targetBmi;
  final double expectedWeeklyChangeKg;

  /// False when a safety rule blocked the automatic deficit/surplus.
  final bool autoTargetApplied;
  final double confidence;
  final String formulaId;

  /// Which target the day follows, e.g. `training` vs `rest`.
  final String dayType;
  final List<ExplainStep> explanation;
  final List<SafetyFlag> safetyFlags;

  int get calorieFloor => NutritionSafetyRules.hardFloorKcal;

  Map<String, Object?> toJson() => <String, Object?>{
        'bmrKcal': bmrKcal,
        'tdeeKcal': tdeeKcal,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'fiberG': fiberG,
        'waterMl': waterMl,
        'bmi': bmi,
        'autoTargetApplied': autoTargetApplied,
        'formulaId': formulaId,
      };
}

/// Result of an evaluation: targets are null when the data is insufficient.
class NutritionEvaluation {
  const NutritionEvaluation({
    this.targets,
    this.issues = const <NutritionIssue>[],
    this.safetyFlags = const <SafetyFlag>[],
  });

  final NutritionTargets? targets;
  final List<NutritionIssue> issues;
  final List<SafetyFlag> safetyFlags;

  bool get isComplete => targets != null;
}

/// Documented safety boundaries of the engine.
class NutritionSafetyRules {
  const NutritionSafetyRules._();

  /// Absolute lower bound of the recommendation (kcal/day).
  static const int hardFloorKcal = 1200;

  /// Male bodies are not pushed below this value with a deficit.
  static const int maleFloorKcal = 1500;

  /// Upper bound to avoid absurd surpluses and data-entry mistakes.
  static const int hardCeilingKcal = 4500;

  /// Maximum deficit used for automatic targets (kcal/day).
  static const int maxDeficitKcal = 750;

  /// Maximum surplus used for automatic targets (kcal/day).
  static const int maxSurplusKcal = 500;

  /// BMI below this value never receives a weight-loss deficit.
  static const double minBmiForDeficit = 18.5;

  /// Automatic deficit/surplus is disabled below this age.
  static const int minAgeForAutoTarget = 18;

  /// Plausible age range accepted by the engine.
  static const int minAge = 14;
  static const int maxAge = 100;

  /// Plausible anthropometric ranges accepted by the engine.
  static const double minHeightCm = 120;
  static const double maxHeightCm = 230;
  static const double minWeightKg = 30;
  static const double maxWeightKg = 300;

  /// Protein intake is capped by this share of total calories.
  static const double maxProteinEnergyShare = 0.40;

  /// Fat never drops below this energy share in automatic targets.
  static const double minFatEnergyShare = 0.20;
  static const double maxFatEnergyShare = 0.40;
}

extension NutritionGoalDisplay on NutritionGoal {
  String get label => switch (this) {
        NutritionGoal.loseWeight => 'کاهش وزن',
        NutritionGoal.gainWeight => 'افزایش وزن',
        NutritionGoal.maintain => 'حفظ وزن',
        NutritionGoal.buildMuscle => 'عضله‌سازی',
        NutritionGoal.improveQuality => 'بهبود کیفیت تغذیه',
        NutritionGoal.habitControl => 'اصلاح عادت غذایی',
      };

  String get description => switch (this) {
        NutritionGoal.loseWeight => 'کسری کنترل‌شده کالری با حفظ پروتئین',
        NutritionGoal.gainWeight => 'افزایش تدریجی وزن با مازاد کم',
        NutritionGoal.maintain => 'ثابت نگه‌داشتن وزن فعلی',
        NutritionGoal.buildMuscle => 'پروتئین بالا و مازاد ملایم',
        NutritionGoal.improveQuality => 'تنوع و کیفیت مواد مغذی',
        NutritionGoal.habitControl => 'ثبات در وعده‌ها بدون سخت‌گیری',
      };
}

extension ActivityLevelDisplay on ActivityLevel {
  String get label => switch (this) {
        ActivityLevel.sedentary => 'کم‌تحرک',
        ActivityLevel.light => 'تحرک کم',
        ActivityLevel.moderate => 'تحرک متوسط',
        ActivityLevel.active => 'پرتحرک',
        ActivityLevel.veryActive => 'خیلی پرتحرک',
      };

  String get description => switch (this) {
        ActivityLevel.sedentary => 'بیشتر روز نشسته، تمرین منظمی نداری',
        ActivityLevel.light => '۱ تا ۳ روز تمرین سبک در هفته',
        ActivityLevel.moderate => '۳ تا ۵ روز تمرین در هفته',
        ActivityLevel.active => '۶ تا ۷ روز تمرین در هفته',
        ActivityLevel.veryActive => 'کار بدنی سنگین یا تمرین روزانه',
      };
}

extension DietPatternDisplay on DietPattern {
  String get label => switch (this) {
        DietPattern.balanced => 'متعادل',
        DietPattern.vegetarian => 'گیاه‌خواری',
        DietPattern.vegan => 'وگان',
        DietPattern.lowCarb => 'کم‌کربوهیدرات',
        DietPattern.highProtein => 'پروتئین بالا',
        DietPattern.mediterranean => 'مدیترانه‌ای',
      };

  String get description => switch (this) {
        DietPattern.balanced => 'ترکیب متعارف درشت‌مغذی‌ها',
        DietPattern.vegetarian => 'بدون گوشت، با لبنیات و تخم‌مرغ',
        DietPattern.vegan => 'بدون هیچ فرآورده حیوانی',
        DietPattern.lowCarb => 'سهم کمتر کربوهیدرات، چربی بیشتر',
        DietPattern.highProtein => 'پروتئین بیشتر برای حفظ عضله',
        DietPattern.mediterranean => 'چربی سالم و سبزیجات فراوان',
      };
}
