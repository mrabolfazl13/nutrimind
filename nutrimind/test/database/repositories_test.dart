import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrimind/core/database/app_database.dart';
import 'package:nutrimind/core/database/repositories/diary_repository.dart';
import 'package:nutrimind/core/database/repositories/food_repository.dart';
import 'package:nutrimind/core/database/repositories/profile_repository.dart';
import 'package:nutrimind/core/database/repositories/water_repository.dart';
import 'package:nutrimind/core/database/repositories/weight_repository.dart';
import 'package:nutrimind/core/utils/persian_text.dart';

AppDatabase _openTestDatabase() {
  return AppDatabase(NativeDatabase.memory());
}

FoodsCompanion _food({
  required String nameFa,
  String category = 'rice',
  double calories = 130,
  double protein = 2.7,
  double carbs = 28,
  double fat = 0.3,
  String? barcode,
}) {
  return FoodsCompanion.insert(
    nameFa: nameFa,
    nameEn: const Value('test food'),
    category: category,
    caloriesPer100g: calories,
    proteinPer100g: Value(protein),
    carbsPer100g: Value(carbs),
    fatPer100g: Value(fat),
    barcode: Value(barcode),
    searchKey: Value(buildSearchKey(nameFa)),
  );
}

void main() {
  late AppDatabase db;
  late FoodRepository foods;
  late DiaryRepository diary;
  late ProfileRepository profiles;
  late WeightRepository weights;
  late WaterRepository water;

  setUp(() async {
    db = _openTestDatabase();
    foods = FoodRepository(db);
    diary = DiaryRepository(db);
    profiles = ProfileRepository(db);
    weights = WeightRepository(db);
    water = WaterRepository(db);
    await db.customStatement('PRAGMA foreign_keys = ON');
  });

  tearDown(() async {
    await db.close();
  });

  group('foods', () {
    test('inserting and reading a food keeps every nutrient', () async {
      final saved = await foods.save(_food(nameFa: 'برنج پخته'));
      final food = await foods.byId(saved.id);
      expect(food, isA<Food>());
      expect(food!.nameFa, 'برنج پخته');
      expect(food.caloriesPer100g, 130);
      expect(food.proteinPer100g, 2.7);
    });

    test('search matches Persian text and ignores Arabic letters', () async {
      await foods.save(_food(nameFa: 'كته زعفرانی'));
      await foods.save(_food(nameFa: 'ماست چکیده', category: 'dairy'));
      final results = await foods.search(
        query: 'کته',
      );
      expect(results.length, 1);
      expect(results.first.nameFa, 'كته زعفرانی');
    });

    test('custom food is flagged and searchable by barcode', () async {
      final draft = CustomFoodDraft(
        nameFa: 'پروتئین بار',
        nameEn: 'protein bar',
        category: 'packaged',
        caloriesPer100g: 380,
        proteinPer100g: 30,
        carbsPer100g: 40,
        fatPer100g: 10,
        fiberPer100g: 5,
        sugarPer100g: 3,
        sodiumPer100gMg: 200,
        defaultPortionGrams: 60,
        barcode: '6260000000001',
      );
      await foods.createCustomFood(draft);
      final found = await foods.byBarcode('6260000000001');
      expect(found, isA<Food>());
      expect(found!.isCustom, isTrue);
      expect(found.verified, isFalse);
    });

    test('deleting a custom food removes its portions and diary rows', () async {
      final foodId = await foods.createCustomFood(
        const CustomFoodDraft(
          nameFa: 'املت خانگی',
          category: 'custom',
          caloriesPer100g: 190,
          proteinPer100g: 12,
          carbsPer100g: 2,
          fatPer100g: 15,
        ),
      );
      await diary.addEntry(
        day: DateTime(2026, 3, 21),
        mealTypeCode: 'breakfast',
        foodId: foodId,
        grams: 120,
      );
      expect(await foods.portionsOf(foodId), isNotEmpty);

      await foods.deleteFood(foodId);

      expect(await foods.byId(foodId), equals(null));
      expect(await foods.portionsOf(foodId), isEmpty);
      expect(await diary.entriesFor(DateTime(2026, 3, 21)), isEmpty);
    });
  });

  group('diary', () {
    test('entries accumulate totals and cascade on food delete', () async {
      final foodId =
          (await foods.save(_food(nameFa: 'برنج پخته', calories: 130, protein: 2.7)))
              .id;
      final day = DateTime(2026, 3, 21);
      await diary.addEntry(
        day: day,
        mealTypeCode: 'lunch',
        foodId: foodId,
        grams: 200,
      );
      await diary.addEntry(
        day: day,
        mealTypeCode: 'dinner',
        foodId: foodId,
        grams: 100,
      );
      final totals = await diary.watchTotals(day).first;
      expect(totals.calories, closeTo(390, 0.001));
      expect(totals.proteinG, closeTo(8.1, 0.001));

      await (db.delete(db.foods)..where((t) => t.id.equals(foodId))).go();
      final entries = await diary.entriesFor(day);
      expect(entries, isEmpty);
    });

    test('dailyTotalsBetween only returns logged days', () async {
      final foodId = (await foods.save(_food(nameFa: 'برنج پخته'))).id;
      await diary.addEntry(
        day: DateTime(2026, 3, 20),
        mealTypeCode: 'lunch',
        foodId: foodId,
        grams: 100,
      );
      await diary.addEntry(
        day: DateTime(2026, 3, 22),
        mealTypeCode: 'lunch',
        foodId: foodId,
        grams: 300,
      );
      final rows = await diary.dailyTotalsBetween(
        DateTime(2026, 3, 19),
        DateTime(2026, 3, 23),
      );
      expect(rows.length, 2);
      expect(rows.first.date, '2026-03-20');
      expect(rows.last.calories, closeTo(390, 0.001));
    });

    test('allEntries returns every day oldest first for export', () async {
      final foodId = (await foods.save(_food(nameFa: 'ماست'))).id;
      await diary.addEntry(
        day: DateTime(2026, 3, 22),
        mealTypeCode: 'breakfast',
        foodId: foodId,
        grams: 100,
      );
      await diary.addEntry(
        day: DateTime(2026, 3, 20),
        mealTypeCode: 'dinner',
        foodId: foodId,
        grams: 200,
      );

      final all = await diary.allEntries();

      expect(all.length, 2);
      expect(all.first.entry.logDate, '2026-03-20');
      expect(all.last.entry.logDate, '2026-03-22');
    });

    test('moving an entry between meals preserves grams', () async {
      final foodId = (await foods.save(_food(nameFa: 'نان سنگک'))).id;
      final id = await diary.addEntry(
        day: DateTime(2026, 3, 21),
        mealTypeCode: 'breakfast',
        foodId: foodId,
        grams: 90,
      );
      await diary.moveToMeal(id, 'lunch');
      final entries = await diary.entriesFor(DateTime(2026, 3, 21));
      expect(entries.single.entry.mealTypeCode, 'lunch');
      expect(entries.single.entry.grams, 90);
    });
  });

  group('profile and measurements', () {
    test('profile upsert keeps a single row', () async {
      await profiles.save(const ProfileDraft(displayName: 'سارا'));
      await profiles.save(const ProfileDraft(displayName: 'سارا', mealsPerDay: 5));
      final profile = await profiles.load();
      expect(profile, isA<Profile>());
      expect(profile!.mealsPerDay, 5);
      final rows = await db.select(db.profiles).get();
      expect(rows.length, 1);
    });

    test('weight is unique per day and keeps the latest value', () async {
      final day = DateTime(2026, 3, 21);
      await weights.upsert(day: day, weightKg: 72.4);
      await weights.upsert(day: day, weightKg: 71.9);
      final all = await weights.all();
      expect(all.length, 1);
      expect(all.single.weightKg, 71.9);
    });

    test('water adds up and resets for a day', () async {
      final day = DateTime(2026, 3, 21);
      await water.add(day, 250);
      await water.add(day, 500);
      expect(await water.totalFor(day), 750);
      await water.resetDay(day);
      expect(await water.totalFor(day), 0);
    });
  });

  test('transaction rolls back on failure', () async {
    expect(
      () => db.transaction(() async {
        await foods.save(_food(nameFa: 'موقت'));
        throw StateError('boom');
      }),
      throwsStateError,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(await foods.count(), 0);
  });
}