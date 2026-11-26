import 'package:drift/drift.dart';

import '../../nutrition/nutrition_models.dart';
import '../app_database.dart';

class ProfileDraft {
  const ProfileDraft({
    this.displayName = '',
    this.gender = Gender.unspecified,
    this.ageYears,
    this.heightCm,
    this.currentWeightKg,
    this.targetWeightKg,
    this.activity = ActivityLevel.light,
    this.goal = NutritionGoal.maintain,
    this.diet = DietPattern.balanced,
    this.mealsPerDay = 3,
    this.allergies = const <String>[],
    this.restrictions = const <String>[],
    this.disliked = const <String>[],
    this.weeklyBudgetToman,
    this.maxCookingMinutes,
    this.hasMedicalCondition = false,
    this.isPregnantOrLactating = false,
    this.onboardingCompleted = true,
  });

  final String displayName;
  final Gender gender;
  final int? ageYears;
  final double? heightCm;
  final double? currentWeightKg;
  final double? targetWeightKg;
  final ActivityLevel activity;
  final NutritionGoal goal;
  final DietPattern diet;
  final int mealsPerDay;
  final List<String> allergies;
  final List<String> restrictions;
  final List<String> disliked;
  final int? weeklyBudgetToman;
  final int? maxCookingMinutes;
  final bool hasMedicalCondition;
  final bool isPregnantOrLactating;
  final bool onboardingCompleted;

  NutritionProfile toNutritionProfile() => NutritionProfile(
        ageYears: ageYears,
        gender: gender,
        heightCm: heightCm,
        weightKg: currentWeightKg,
        targetWeightKg: targetWeightKg,
        activity: activity,
        goal: goal,
        diet: diet,
        mealsPerDay: mealsPerDay,
        hasMedicalCondition: hasMedicalCondition,
        pregnantOrLactating: isPregnantOrLactating,
      );
}

extension ProfileRowMapping on Profile {
  NutritionProfile toNutritionProfile() => NutritionProfile(
        ageYears: ageYears,
        gender: Gender.fromCode(genderCode),
        heightCm: heightCm,
        weightKg: currentWeightKg,
        targetWeightKg: targetWeightKg,
        activity: ActivityLevel.fromCode(activityLevelCode),
        goal: NutritionGoal.fromCode(goalCode),
        diet: DietPattern.fromCode(dietPatternCode),
        mealsPerDay: mealsPerDay,
        hasMedicalCondition: hasMedicalCondition,
        pregnantOrLactating: isPregnantOrLactating,
      );
}

class ProfileRepository {
  ProfileRepository(this._db);

  final AppDatabase _db;

  Stream<Profile?> watch() {
    return (_db.select(_db.profiles)..where((t) => t.id.equals(1)))
        .watchSingleOrNull();
  }

  Future<Profile?> load() {
    return (_db.select(_db.profiles)..where((t) => t.id.equals(1)))
        .getSingleOrNull();
  }

  Future<void> save(ProfileDraft draft) async {
    final existing = await load();
    final companion = ProfilesCompanion(
      id: const Value(1),
      displayName: Value(draft.displayName),
      genderCode: Value(draft.gender.name),
      ageYears: Value(draft.ageYears),
      heightCm: Value(draft.heightCm),
      currentWeightKg: Value(draft.currentWeightKg),
      targetWeightKg: Value(draft.targetWeightKg),
      activityLevelCode: Value(draft.activity.name),
      goalCode: Value(draft.goal.name),
      dietPatternCode: Value(draft.diet.name),
      mealsPerDay: Value(draft.mealsPerDay),
      allergiesJson: Value(_encode(draft.allergies)),
      restrictionsJson: Value(_encode(draft.restrictions)),
      dislikedJson: Value(_encode(draft.disliked)),
      weeklyBudgetToman: Value(draft.weeklyBudgetToman),
      maxCookingMinutes: Value(draft.maxCookingMinutes),
      hasMedicalCondition: Value(draft.hasMedicalCondition),
      isPregnantOrLactating: Value(draft.isPregnantOrLactating),
      onboardingCompleted: Value(draft.onboardingCompleted),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(companion);
    } else {
      await (_db.update(_db.profiles)..where((t) => t.id.equals(1)))
          .write(companion);
    }
  }

  Future<void> updateWeight(double weightKg) async {
    await (_db.update(_db.profiles)..where((t) => t.id.equals(1)))
        .write(ProfilesCompanion(
      currentWeightKg: Value(weightKg),
      updatedAt: Value(DateTime.now()),
    ));
  }

  Future<void> completeOnboarding(ProfileDraft draft) =>
      save(ProfileDraft(
        displayName: draft.displayName,
        gender: draft.gender,
        ageYears: draft.ageYears,
        heightCm: draft.heightCm,
        currentWeightKg: draft.currentWeightKg,
        targetWeightKg: draft.targetWeightKg,
        activity: draft.activity,
        goal: draft.goal,
        diet: draft.diet,
        mealsPerDay: draft.mealsPerDay,
        allergies: draft.allergies,
        restrictions: draft.restrictions,
        disliked: draft.disliked,
        weeklyBudgetToman: draft.weeklyBudgetToman,
        maxCookingMinutes: draft.maxCookingMinutes,
        hasMedicalCondition: draft.hasMedicalCondition,
        isPregnantOrLactating: draft.isPregnantOrLactating,
        onboardingCompleted: true,
      ));

  static String _encode(List<String> values) {
    if (values.isEmpty) return '[]';
    final escaped = values.map((String v) => '"' + v.replaceAll('"', '') + '"');
    return '[' + escaped.join(',') + ']';
  }
}
