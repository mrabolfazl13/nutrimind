import 'package:drift/drift.dart';

/// Food categories used across search, seeding and reporting.
/// Stored as stable string codes (never localized text).
class FoodCategories {
  static const rice = 'rice';
  static const bread = 'bread';
  static const iranianDish = 'iranian_dish';
  static const dairy = 'dairy';
  static const fruit = 'fruit';
  static const vegetable = 'vegetable';
  static const legume = 'legume';
  static const nut = 'nut';
  static const meat = 'meat';
  static const fish = 'fish';
  static const drink = 'drink';
  static const fastFood = 'fast_food';
  static const international = 'international';
  static const packaged = 'packaged';
  static const sweet = 'sweet';
  static const other = 'other';
  static const custom = 'custom';

  static const all = <String>[
    rice, bread, iranianDish, dairy, fruit, vegetable, legume, nut, meat,
    fish, drink, fastFood, international, packaged, sweet, other, custom,
  ];
}

@TableIndex(name: 'idx_foods_search_key', columns: {#searchKey})
@TableIndex(name: 'idx_foods_category', columns: {#category})
@TableIndex(name: 'idx_foods_barcode', columns: {#barcode})
class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nameFa => text().withLength(min: 1, max: 160)();
  TextColumn get nameEn => text().nullable()();
  TextColumn get category => text()();
  TextColumn get barcode => text().nullable()();

  /// Nutrients are stored per 100 g (edible portion).
  RealColumn get caloriesPer100g => real()();
  RealColumn get proteinPer100g => real().withDefault(const Constant(0))();
  RealColumn get carbsPer100g => real().withDefault(const Constant(0))();
  RealColumn get fatPer100g => real().withDefault(const Constant(0))();
  RealColumn get fiberPer100g => real().withDefault(const Constant(0))();
  RealColumn get sugarPer100g => real().nullable()();
  RealColumn get sodiumPer100gMg => real().nullable()();

  RealColumn get defaultPortionGrams => real().withDefault(const Constant(100))();
  TextColumn get sourceNote => text().withDefault(const Constant(''))();
  IntColumn get confidence => integer().withDefault(const Constant(60))();
  BoolColumn get verified => boolean().withDefault(const Constant(false))();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  TextColumn get searchKey => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_portions_food', columns: {#foodId})
class FoodPortions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get foodId => integer().references(Foods, #id, onDelete: KeyAction.cascade)();
  TextColumn get label => text()();
  RealColumn get grams => real()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Single-row table (id == 1) holding the nutrition profile.
class Profiles extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get displayName => text().withDefault(const Constant(''))();
  TextColumn get genderCode => text().withDefault(const Constant('unspecified'))();
  IntColumn get birthYear => integer().nullable()();
  IntColumn get ageYears => integer().nullable()();
  RealColumn get heightCm => real().nullable()();
  RealColumn get currentWeightKg => real().nullable()();
  RealColumn get targetWeightKg => real().nullable()();
  TextColumn get activityLevelCode => text().withDefault(const Constant('light'))();
  TextColumn get goalCode => text().withDefault(const Constant('maintain'))();
  TextColumn get dietPatternCode => text().withDefault(const Constant('balanced'))();
  IntColumn get mealsPerDay => integer().withDefault(const Constant(3))();
  TextColumn get allergiesJson => text().withDefault(const Constant('[]'))();
  TextColumn get restrictionsJson => text().withDefault(const Constant('[]'))();
  TextColumn get dislikedJson => text().withDefault(const Constant('[]'))();
  IntColumn get weeklyBudgetToman => integer().nullable()();
  IntColumn get maxCookingMinutes => integer().nullable()();
  BoolColumn get onboardingCompleted => boolean().withDefault(const Constant(false))();
  BoolColumn get hasMedicalCondition => boolean().withDefault(const Constant(false))();
  BoolColumn get isPregnantOrLactating => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_entries_date', columns: {#logDate})
@TableIndex(name: 'idx_entries_food', columns: {#foodId})
class MealEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get logDate => text().withLength(min: 10, max: 10)();
  TextColumn get mealTypeCode => text()();
  IntColumn get foodId => integer().references(Foods, #id, onDelete: KeyAction.cascade)();
  RealColumn get grams => real()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_weight_date', columns: {#logDate}, unique: true)
class WeightLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get logDate => text().withLength(min: 10, max: 10)();
  RealColumn get weightKg => real()();
  RealColumn get bodyFatPercent => real().nullable()();
  RealColumn get waistCm => real().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@TableIndex(name: 'idx_water_date', columns: {#logDate})
class WaterLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get logDate => text().withLength(min: 10, max: 10)();
  IntColumn get milliliters => integer()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {key};
}

/// Connector settings for optional third-party AI. The API key itself never
/// lives here; it is kept in the platform keychain (see SecureKeyStore).
class AiSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get providerId => text().withDefault(const Constant('none'))();
  TextColumn get modelId => text().withDefault(const Constant(''))();
  BoolColumn get onlineEnabled => boolean().withDefault(const Constant(false))();
  BoolColumn get consentGranted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
